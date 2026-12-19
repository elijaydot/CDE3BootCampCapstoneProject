import argparse
import os
from datetime import datetime, timezone

import psycopg2
from dotenv import load_dotenv
from psycopg2 import sql

from cdebite.config import lake_client
from cdebite.raw_writer import write_raw

load_dotenv()

SCHEMA = os.getenv("SUPABASE_SCHEMA", "cde_capstone_project")

# table -> column that tells us a row is new or changed.
# None means "copy the whole table every run" (small tables with no change column).
TABLES = {
    "couriers": None,
    "users": "updated_at",
    "restaurants": "updated_at",
    "orders": "updated_at",
    "payments": "updated_at",
    "order_items": "created_at",
}


def build_query(table, watermark, start, end):
    base = sql.SQL("select * from {}.{}").format(sql.Identifier(SCHEMA), sql.Identifier(table))
    if watermark is None or start is None:
        return base, ()
    # 1 day overlap on purpose: catches rows committed late. Duplicates are removed in dbt.
    condition = sql.SQL(
        " where {col} >= %s::timestamptz - interval '1 day' and {col} < %s::timestamptz"
    ).format(col=sql.Identifier(watermark))
    return base + condition, (start, end)


def connect():
    return psycopg2.connect(
        host=os.environ["SUPABASE_HOST"],
        port=os.environ["SUPABASE_PORT"],
        user=os.environ["SUPABASE_USER"],
        password=os.environ["SUPABASE_PASSWORD"],
        dbname=os.environ["SUPABASE_DB"],
        sslmode="require",
        connect_timeout=20,
    )


def extract(table, load_date, start=None, end=None):
    if table not in TABLES:
        raise ValueError(f"Unknown table '{table}'. Choose from {sorted(TABLES)}")
    query, params = build_query(table, TABLES[table], start, end)
    conn = connect()
    try:
        with conn.cursor() as cur:
            cur.execute(query, params)
            columns = [d.name for d in cur.description]
            rows = cur.fetchall()
    finally:
        conn.close()

    bucket = os.environ["LAKE_BUCKET"]
    key = f"raw/postgres/{table}/load_date={load_date}/{table}.parquet"
    count = write_raw(
        lake_client(),
        bucket,
        key,
        columns,
        rows,
        source="postgres",
        source_object=f"{SCHEMA}.{table}",
        batch_id=f"postgres.{table}:{load_date}",
    )
    print(f"{table}: wrote {count} rows to s3://{bucket}/{key}")
    return count


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Copy one Postgres table into the raw lake")
    parser.add_argument("table", choices=sorted(TABLES))
    parser.add_argument("--load-date", default=datetime.now(timezone.utc).date().isoformat())
    parser.add_argument("--start", help="only rows changed since this timestamp (ISO)")
    parser.add_argument("--end", default=datetime.now(timezone.utc).isoformat())
    args = parser.parse_args()
    extract(args.table, args.load_date, args.start, args.end)
