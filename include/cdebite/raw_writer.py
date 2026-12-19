import io
import json
import re
from datetime import datetime, timezone

import pyarrow as pa
import pyarrow.parquet as pq


def snake(name: str) -> str:
    """'Full Name ' -> 'full_name'."""
    return re.sub(r"[^0-9a-z]+", "_", name.strip().lower()).strip("_")


def as_text(value):
    """Raw layer keeps every value as text, so an odd value can never break a load."""
    if value is None:
        return None
    if isinstance(value, (dict, list)):
        return json.dumps(value, default=str)
    return str(value)


def write_raw(s3, bucket, key, columns, rows, *, source, source_object, batch_id):
    """Write rows as an all-text Parquet file at `key`.
    Same key + same input = same result, so re-running never duplicates data."""
    loaded_at = datetime.now(timezone.utc).isoformat()
    data = {
        snake(col): pa.array([as_text(row[i]) for row in rows], type=pa.string())
        for i, col in enumerate(columns)
    }
    metadata = {
        "_source": source,
        "_source_object": source_object,
        "_batch_id": batch_id,
        "_loaded_at": loaded_at,
    }
    for name, value in metadata.items():
        data[name] = pa.array([value] * len(rows), type=pa.string())

    buffer = io.BytesIO()
    pq.write_table(pa.table(data), buffer, compression="snappy")
    s3.put_object(Bucket=bucket, Key=key, Body=buffer.getvalue())
    return len(rows)
