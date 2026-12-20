import os

import gspread
from dotenv import load_dotenv

load_dotenv()
client = gspread.service_account(filename=os.environ["GOOGLE_SA_FILE"])
sheets = {
    "contracts": "SHEET_CONTRACTS_ID",
    "promos": "SHEET_PROMOS_ID",
    "shifts": "SHEET_SHIFTS_ID",
    "refunds": "SHEET_REFUNDS_ID",
}
for name, env_var in sheets.items():
    rows = client.open_by_key(os.environ[env_var]).sheet1.get_all_values()
    print(f"{name}: {len(rows) - 1} data rows")
    print("   header:", rows[0])
