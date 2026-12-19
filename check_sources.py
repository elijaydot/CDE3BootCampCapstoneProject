import os

import boto3
import psycopg2
from dotenv import load_dotenv
from psycopg2 import sql

load_dotenv()


def check_postgres():
    print("--- Postgres ---")
    conn = psycopg2.connect(
        host=os.environ["SUPABASE_HOST"],
        port=os.environ["SUPABASE_PORT"],
        user=os.environ["SUPABASE_USER"],
        password=os.environ["SUPABASE_PASSWORD"],
        dbname=os.environ["SUPABASE_DB"],
        sslmode="require",
        connect_timeout=20,
    )
    cur = conn.cursor()
    cur.execute(
        "select table_name from information_schema.tables "
        "where table_schema = 'cde_capstone_project' order by 1"
    )
    for (table,) in cur.fetchall():
        cur.execute(
            sql.SQL("select count(*) from cde_capstone_project.{}").format(sql.Identifier(table))
        )
        print(f"{table}: {cur.fetchone()[0]} rows")
    conn.close()


def check_s3():
    print("--- S3 ---")
    s3 = boto3.client(
        "s3",
        region_name=os.environ["AWS_REGION"],
        aws_access_key_id=os.environ["AWS_SOURCE_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["AWS_SOURCE_SECRET_ACCESS_KEY"],
    )
    bucket, prefix = os.environ["SOURCE_BUCKET"], os.environ["SOURCE_PREFIX"]
    count, size, examples = 0, 0, []
    for page in s3.get_paginator("list_objects_v2").paginate(Bucket=bucket, Prefix=prefix):
        for obj in page.get("Contents", []):
            count += 1
            size += obj["Size"]
            if len(examples) < 8:
                examples.append(obj["Key"])
    print(f"{count} objects, {size / 1_000_000:.1f} MB")
    for key in examples:
        print("  ", key)


for check in (check_postgres, check_s3):
    try:
        check()
    except Exception as exc:  # show the error type and message, nothing secret
        print(f"FAILED: {type(exc).__name__}: {exc}")
