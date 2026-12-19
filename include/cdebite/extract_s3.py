import argparse
import io
import json
import os
import re

import pyarrow.parquet as pq
from botocore.exceptions import ClientError
from dotenv import load_dotenv

from cdebite.config import lake_client, source_client
from cdebite.raw_writer import write_raw

load_dotenv()

ENTITIES = ["app_events", "driver_gps_pings"]
PARTITION = re.compile(r"year=(\d{4})/month=(\d{2})/day=(\d{2})/")


def load_manifest(s3, bucket, key):
    """The manifest is our notebook of 'source file -> version already copied'."""
    try:
        return json.loads(s3.get_object(Bucket=bucket, Key=key)["Body"].read())
    except ClientError as err:
        if err.response["Error"]["Code"] == "NoSuchKey":
            return {}
        raise


def list_source_files(src, bucket, prefix):
    for page in src.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=prefix):
        for obj in page.get("Contents", []):
            if obj["Key"].endswith(".parquet"):
                yield obj["Key"], obj["ETag"].strip('"')


def extract_entity(entity):
    src, lake = source_client(), lake_client()
    src_bucket, src_prefix = os.environ["SOURCE_BUCKET"], os.environ["SOURCE_PREFIX"]
    lake_bucket = os.environ["LAKE_BUCKET"]
    manifest_key = f"raw/_manifests/s3_{entity}.json"
    manifest = load_manifest(lake, lake_bucket, manifest_key)

    copied = skipped = rows_written = 0
    for key, etag in list_source_files(src, src_bucket, f"{src_prefix}{entity}/"):
        if manifest.get(key) == etag:  # already copied and unchanged
            skipped += 1
            continue
        match = PARTITION.search(key)
        if not match:
            print(f"  skipping unexpected path: {key}")
            continue
        year, month, day = match.groups()

        body = src.get_object(Bucket=src_bucket, Key=key)["Body"].read()
        table = pq.read_table(io.BytesIO(body))
        names = table.column_names
        # year/month/day only exist in the folder path, so we add them as columns
        columns = names + ["year", "month", "day"]
        rows = [tuple(r[c] for c in names) + (year, month, day) for r in table.to_pylist()]

        dest = f"raw/s3/{entity}/year={year}/month={month}/day={day}/{entity}.parquet"
        rows_written += write_raw(
            lake,
            lake_bucket,
            dest,
            columns,
            rows,
            source="s3",
            source_object=key,
            batch_id=f"s3.{entity}:{year}-{month}-{day}",
        )
        manifest[key] = etag  # remember it only after the data file was written
        copied += 1

    lake.put_object(
        Bucket=lake_bucket,
        Key=manifest_key,
        Body=json.dumps(manifest, indent=2, sort_keys=True).encode(),
    )
    print(f"{entity}: copied {copied} files ({rows_written} rows), skipped {skipped} unchanged")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Copy S3 telemetry files into the raw lake")
    parser.add_argument("entity", nargs="?", choices=ENTITIES, help="default: both")
    args = parser.parse_args()
    for name in [args.entity] if args.entity else ENTITIES:
        extract_entity(name)
