import io
import os

import pyarrow.parquet as pq
from dotenv import load_dotenv

from cdebite.config import lake_client

load_dotenv()
s3 = lake_client()
bucket = os.environ["LAKE_BUCKET"]

for page in s3.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix="raw/"):
    for obj in page.get("Contents", []):
        if not obj["Key"].endswith(".parquet"):
            continue
        body = s3.get_object(Bucket=bucket, Key=obj["Key"])["Body"].read()
        rows = pq.ParquetFile(io.BytesIO(body)).metadata.num_rows
        print(f"{rows:>7} rows  {obj['Key']}")