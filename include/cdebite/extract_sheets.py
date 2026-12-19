import argparse
import hashlib
import json
import os
from datetime import datetime, timezone

from botocore.exceptions import ClientError
from dotenv import load_dotenv

from cdebite.config import lake_client, sheets_client
from cdebite.raw_writer import write_raw

load_dotenv()

# lake name -> (env var holding the sheet ID, the header row we expect)
SHEETS = {
    "restaurant_commission_contracts": (
        "SHEET_CONTRACTS_ID",
        [
            "contract_id",
            "restaurant_id",
            "restaurant_name",
            "commission_pct",
            "onboarding_fee",
            "effective_from",
            "effective_to",
        ],
    ),
    "marketing_campaigns_promos": (
        "SHEET_PROMOS_ID",
        [
            "campaign_promo_id",
            "campaign_name",
            "promo_code",
            "discount_type",
            "discount_value",
            "min_order_subtotal",
            "start_date",
            "end_date",
            "target_city",
        ],
    ),
    "courier_shifts_incentives": (
        "SHEET_SHIFTS_ID",
        [
            "shift_id",
            "courier_id",
            "city",
            "vehicle_type",
            "shift_start_ts",
            "shift_end_ts",
            "base_hourly_rate",
            "peak_bonus_per_order",
        ],
    ),
    "support_refunds_disputes": (
        "SHEET_REFUNDS_ID",
        ["ticket_id", "order_id", "reason", "refund_amount", "status", "created_at"],
    ),
}
MANIFEST_KEY = "raw/_manifests/sheets.json"


def load_manifest(s3, bucket):
    try:
        return json.loads(s3.get_object(Bucket=bucket, Key=MANIFEST_KEY)["Body"].read())
    except ClientError as err:
        if err.response["Error"]["Code"] == "NoSuchKey":
            return {}
        raise


def extract_sheets(names, load_date):
    gc, lake = sheets_client(), lake_client()
    bucket = os.environ["LAKE_BUCKET"]
    manifest = load_manifest(lake, bucket)

    for name in names:
        env_var, expected = SHEETS[name]
        values = gc.open_by_key(os.environ[env_var]).sheet1.get_all_values()
        header, data = values[0], values[1:]
        # Data contract: stop loudly if someone renamed or removed a column.
        missing = [c for c in expected if c not in header]
        if missing:
            raise ValueError(f"{name}: expected columns missing from sheet: {missing}")
        data = [row + [""] * (len(header) - len(row)) for row in data]  # pad short rows

        # Static sheets: skip when the content has not changed since the last copy.
        fingerprint = hashlib.sha256(json.dumps(values).encode()).hexdigest()
        if manifest.get(name) == fingerprint:
            print(f"{name}: unchanged, skipped")
            continue

        key = f"raw/sheets/{name}/load_date={load_date}/{name}.parquet"
        count = write_raw(
            lake,
            bucket,
            key,
            header,
            data,
            source="google_sheets",
            source_object=name,
            batch_id=f"sheets.{name}:{load_date}",
        )
        manifest[name] = fingerprint
        print(f"{name}: wrote {count} rows to s3://{bucket}/{key}")

    lake.put_object(
        Bucket=bucket,
        Key=MANIFEST_KEY,
        Body=json.dumps(manifest, indent=2, sort_keys=True).encode(),
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Copy the four Google Sheets into the raw lake")
    parser.add_argument("name", nargs="?", choices=sorted(SHEETS), help="default: all four")
    parser.add_argument("--load-date", default=datetime.now(timezone.utc).date().isoformat())
    args = parser.parse_args()
    extract_sheets([args.name] if args.name else sorted(SHEETS), args.load_date)
