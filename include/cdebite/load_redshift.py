"""Load the raw S3 lake into Redshift schema raw_data.

Usage (from the project root, with PYTHONPATH=include):
    python -m cdebite.load_redshift create
    python -m cdebite.load_redshift load [entity ...]
    python -m cdebite.load_redshift verify
"""
import io
import os
import sys

import pyarrow.parquet as pq

from cdebite.config import lake_client, redshift_connection

# table name -> folder in the lake
ENTITIES = {
    "couriers": "raw/postgres/couriers/",
    "users": "raw/postgres/users/",
    "restaurants": "raw/postgres/restaurants/",
    "orders": "raw/postgres/orders/",
    "payments": "raw/postgres/payments/",
    "order_items": "raw/postgres/order_items/",
    "app_events": "raw/s3/app_events/",
    "driver_gps_pings": "raw/s3/driver_gps_pings/",
    "restaurant_commission_contracts": "raw/sheets/restaurant_commission_contracts/",
    "marketing_campaigns_promos": "raw/sheets/marketing_campaigns_promos/",
    "courier_shifts_incentives": "raw/sheets/courier_shifts_incentives/",
    "support_refunds_disputes": "raw/sheets/support_refunds_disputes/",
}

EXPECTED = {
    "couriers": 150,
    "users": 2000,
    "restaurants": 120,
    "orders": 15500,
    "payments": 17327,
    "order_items": 38754,
    "app_events": 77490,
    "driver_gps_pings": 80073,
    "restaurant_commission_contracts": 240,
    "marketing_campaigns_promos": 5,
    "courier_shifts_incentives": 3472,
    "support_refunds_disputes": 662,
}

DEFAULT_LEN = 1024          # bytes per text column
WIDE = {"event_properties": 65535}   # JSON text needs the maximum


def lake_columns(s3, bucket, prefix):
    """Column names of the first Parquet file under a lake folder."""
    resp = s3.list_objects_v2(Bucket=bucket, Prefix=prefix)
    keys = sorted(o["Key"] for o in resp.get("Contents", [])
                  if o["Key"].endswith(".parquet"))
    if not keys:
        raise SystemExit(f"No parquet files under s3://{bucket}/{prefix}")
    body = s3.get_object(Bucket=bucket, Key=keys[0])["Body"].read()
    return pq.read_schema(io.BytesIO(body)).names


def create_tables():
    s3 = lake_client()
    bucket = os.environ["LAKE_BUCKET"]
    conn = redshift_connection()
    conn.autocommit = False
    try:
        with conn.cursor() as cur:
            for table, prefix in ENTITIES.items():
                cols = lake_columns(s3, bucket, prefix)
                col_sql = ", ".join(
                    f'"{c}" VARCHAR({WIDE.get(c, DEFAULT_LEN)})' for c in cols
                )
                cur.execute(
                    f'CREATE TABLE IF NOT EXISTS raw_data."{table}" ({col_sql})'
                )
                print(f"{table}: {len(cols)} columns")
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def load_tables(names):
    bucket = os.environ["LAKE_BUCKET"]
    role = os.environ["REDSHIFT_COPY_ROLE_ARN"]
    conn = redshift_connection()
    conn.autocommit = False
    try:
        for table in names:
            prefix = ENTITIES[table]
            with conn.cursor() as cur:
                try:
                    # delete + copy in ONE transaction: safe to re-run
                    cur.execute(f'DELETE FROM raw_data."{table}"')
                    cur.execute(
                        f'COPY raw_data."{table}" FROM %s IAM_ROLE %s FORMAT AS PARQUET',
                        (f"s3://{bucket}/{prefix}", role),
                    )
                    conn.commit()
                except Exception:
                    conn.rollback()
                    raise
                cur.execute(f'SELECT count(*) FROM raw_data."{table}"')
                print(f"{table}: loaded {cur.fetchone()[0]} rows")
    finally:
        conn.close()


def verify():
    conn = redshift_connection()
    bad = 0
    try:
        with conn.cursor() as cur:
            for table, expected in EXPECTED.items():
                cur.execute(f'SELECT count(*) FROM raw_data."{table}"')
                got = cur.fetchone()[0]
                status = "OK" if got == expected else "MISMATCH"
                bad += got != expected
                print(f"{status:9} {table}: {got} (expected {expected})")
    finally:
        conn.close()
    print("ALL GOOD" if bad == 0 else f"{bad} table(s) wrong")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "create":
        create_tables()
    elif cmd == "load":
        names = sys.argv[2:] or list(ENTITIES)
        load_tables(names)
    elif cmd == "verify":
        verify()
    else:
        print(__doc__)