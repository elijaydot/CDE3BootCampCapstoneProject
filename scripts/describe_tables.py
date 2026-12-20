import os

import psycopg2
from dotenv import load_dotenv
from psycopg2 import sql

load_dotenv()
SCHEMA = "cde_capstone_project"
conn = psycopg2.connect(
    host=os.environ["SUPABASE_HOST"],
    port=os.environ["SUPABASE_PORT"],
    user=os.environ["SUPABASE_USER"],
    password=os.environ["SUPABASE_PASSWORD"],
    dbname=os.environ["SUPABASE_DB"],
    sslmode="require",
)
cur = conn.cursor()
cur.execute(
    "select table_name from information_schema.tables where table_schema = %s order by 1",
    (SCHEMA,),
)
for (table,) in cur.fetchall():
    cur.execute(
        sql.SQL("select count(*) from {}.{}").format(sql.Identifier(SCHEMA), sql.Identifier(table))
    )
    print(f"\n{table}: {cur.fetchone()[0]} rows")
    cur.execute(
        "select column_name, data_type from information_schema.columns "
        "where table_schema = %s and table_name = %s order by ordinal_position",
        (SCHEMA, table),
    )
    for name, dtype in cur.fetchall():
        print(f"   {name} ({dtype})")
conn.close()
