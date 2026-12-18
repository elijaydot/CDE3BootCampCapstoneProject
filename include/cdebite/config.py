import os

import boto3
from dotenv import load_dotenv

load_dotenv()


def lake_client():
    """S3 client for YOUR lake bucket (personal account). Uses the named profile
    on your laptop; inside Docker/CI it falls back to the default credential chain."""
    profile = os.getenv("AWS_PLATFORM_PROFILE") or None
    session = boto3.Session(profile_name=profile, region_name=os.environ["AWS_REGION"])
    return session.client("s3")



def source_client():
    """S3 client for the CDE SOURCE bucket (read-only keys from the CDE account)."""
    session = boto3.Session(
        aws_access_key_id=os.environ["AWS_SOURCE_ACCESS_KEY_ID"],
        aws_secret_access_key=os.environ["AWS_SOURCE_SECRET_ACCESS_KEY"],
        region_name=os.environ["AWS_REGION"],
    )
    return session.client("s3")




def sheets_client():
    """Google Sheets client that logs in as the read-only service account."""
    import gspread

    return gspread.service_account(filename=os.environ["GOOGLE_SA_FILE"])