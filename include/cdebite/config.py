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