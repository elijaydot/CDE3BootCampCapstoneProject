"""Run dbt with Redshift credentials fetched from Secrets Manager.

Usage: python -m cdebite.dbt_cli <any dbt command>   e.g.  debug, run, test, build
"""

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from cdebite.config import platform_session

DBT_DIR = Path(__file__).resolve().parents[2] / "dbt_cdebite"


def _dbt_binary() -> str:
    """Use the dbt installed next to the running Python (works in a venv on
    Windows, Linux and inside the Docker image); fall back to PATH."""
    exe = "dbt.exe" if os.name == "nt" else "dbt"
    candidate = Path(sys.executable).parent / exe
    return str(candidate) if candidate.exists() else (shutil.which("dbt") or "dbt")


def main():
    sm = platform_session().client("secretsmanager")
    secret = json.loads(
        sm.get_secret_value(SecretId=os.environ["REDSHIFT_SECRET_ARN"])["SecretString"]
    )
    env = dict(
        os.environ,
        DBT_REDSHIFT_HOST=os.environ["REDSHIFT_HOST"],
        DBT_REDSHIFT_USER=secret["username"],
        DBT_REDSHIFT_PASSWORD=secret["password"],
    )
    cmd = [_dbt_binary(), *sys.argv[1:]]
    sys.exit(subprocess.call(cmd, cwd=DBT_DIR, env=env))


if __name__ == "__main__":
    main()
