from cdebite.config import redshift_connection
from cdebite.load_redshift import ENTITIES

META = {"_source", "_source_object", "_batch_id", "_loaded_at"}
MASKED = {"full_name", "email", "phone_number", "street_address"}  # personal data: never printed
SKIP_DISTINCT = {"event_properties"}
MAX_VALUES = 12

conn = redshift_connection()
cur = conn.cursor()

for table in ENTITIES:
    cur.execute(
        "select column_name from information_schema.columns "
        f"where table_schema='raw_data' and table_name='{table}' order by ordinal_position"
    )
    cols = [r[0] for r in cur.fetchall() if r[0] not in META]

    aggs = ", ".join(
        f'count(distinct "{c}"), count("{c}")' if c not in SKIP_DISTINCT else f'0, count("{c}")'
        for c in cols
    )
    cur.execute(f'select count(*), {aggs} from raw_data."{table}"')
    row = cur.fetchone()
    total = row[0]
    print(f"\n=== {table} ({total} rows)")

    cur.execute("select " + ", ".join(f'"{c}"' for c in cols) + f' from raw_data."{table}" limit 2')
    for i, r in enumerate(cur.fetchall(), 1):
        pairs = [
            f"{c}={'<masked>' if c in MASKED else str(v)[:60]}"
            for c, v in zip(cols, r, strict=True)
        ]
        print(f"  sample{i}: " + " | ".join(pairs))

    for idx, c in enumerate(cols):
        distinct, nonnull = row[1 + 2 * idx], row[2 + 2 * idx]
        line = f"  {c}: distinct={distinct} nulls={total - nonnull}"
        if c not in MASKED and c not in SKIP_DISTINCT and 0 < distinct <= MAX_VALUES:
            cur.execute(f'select distinct "{c}" from raw_data."{table}" order by 1')
            line += " values=" + str([str(v[0]) for v in cur.fetchall()])
        print(line)

conn.close()
