from dotenv import load_dotenv

from cdebite.config import redshift_connection

load_dotenv()
SCHEMAS = ["raw_data", "staging", "intermediate", "core", "marts"]

conn = redshift_connection()
conn.autocommit = True
with conn.cursor() as cur:
    cur.execute("select current_user, current_database()")
    print(cur.fetchone())
    for schema in SCHEMAS:
        cur.execute(f"create schema if not exists {schema}")
    cur.execute(
        "select nspname from pg_namespace where nspname in %s order by 1",
        (tuple(SCHEMAS),),
    )
    print([row[0] for row in cur.fetchall()])
conn.close()