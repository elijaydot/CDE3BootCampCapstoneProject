import io
import os

import boto3
import pyarrow.parquet as pq
from dotenv import load_dotenv

load_dotenv()
s3 = boto3.client(
    "s3",
    region_name=os.environ["AWS_REGION"],
    aws_access_key_id=os.environ["AWS_SOURCE_ACCESS_KEY_ID"],
    aws_secret_access_key=os.environ["AWS_SOURCE_SECRET_ACCESS_KEY"],
)
bucket, prefix = os.environ["SOURCE_BUCKET"], os.environ["SOURCE_PREFIX"]

entities = {}
for page in s3.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=prefix):
    for obj in page.get("Contents", []):
        key = obj["Key"]
        if key.endswith(".parquet"):
            entities.setdefault(key[len(prefix) :].split("/")[0], []).append(key)

for entity, keys in sorted(entities.items()):
    keys.sort()
    print(f"\n{entity}: {len(keys)} files")
    print(f"  first: {keys[0]}")
    print(f"  last:  {keys[-1]}")
    body = s3.get_object(Bucket=bucket, Key=keys[0])["Body"].read()
    parquet = pq.ParquetFile(io.BytesIO(body))
    print(f"  rows in first file: {parquet.metadata.num_rows}")
    for field in parquet.schema_arrow:
        print(f"  {field.name}: {field.type}")
