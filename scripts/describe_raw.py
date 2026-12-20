from collections import defaultdict

from cdebite.config import redshift_connection

conn = redshift_connection()
cur = conn.cursor()
cur.execute("""
    select table_name, column_name
    from information_schema.columns
    where table_schema = 'raw_data'
    order by table_name, ordinal_position
""")

columns = defaultdict(list)
for table, column in cur.fetchall():
    columns[table].append(column)

for table, cols in columns.items():
    print(f"{table}\n  {', '.join(cols)}\n")

conn.close()
