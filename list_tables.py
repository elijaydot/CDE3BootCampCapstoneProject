import os

import psycopg2
from dotenv import load_dotenv

load_dotenv()
conn = psycopg2.connect(
    host=os.environ["SUPABASE_HOST"],
    port=os.environ["SUPABASE_PORT"],
    user=os.environ["SUPABASE_USER"],
    password=os.environ["SUPABASE_PASSWORD"],
    dbname=os.environ["SUPABASE_DB"],
    sslmode="require",
)
cur = conn.cursor()
cur.execute("select current_user, current_database()")
print(cur.fetchone())
cur.execute(
    "select schemaname, tablename from pg_catalog.pg_tables "
    "where schemaname not in ('pg_catalog', 'information_schema') "
    "order by 1, 2"
)
for schema, table in cur.fetchall():
    print(f"{schema}.{table}")
conn.close()
