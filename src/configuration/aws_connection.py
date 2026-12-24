import boto3
import os
from src.constants import AWS_SECRET_ACCESS_KEY_ENV_KEY, AWS_ACCESS_KEY_ID_ENV_KEY, REGION_NAME


class S3Client:

    s3_client = None
    s3_resource = None

    def __init__(self, region_name=REGION_NAME):
        """
        Creates an S3 connection. Uses AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY
        if set; otherwise falls back to boto3's default credential chain
        (e.g. the IAM role attached to the EC2 instance).
        """
        if S3Client.s3_resource is None or S3Client.s3_client is None:
            access_key_id = os.getenv(AWS_ACCESS_KEY_ID_ENV_KEY)
            secret_access_key = os.getenv(AWS_SECRET_ACCESS_KEY_ENV_KEY)
            if bool(access_key_id) != bool(secret_access_key):
                raise Exception(
                    f"Set both {AWS_ACCESS_KEY_ID_ENV_KEY} and {AWS_SECRET_ACCESS_KEY_ENV_KEY}, or neither (to use an IAM role)."
                )
            session = boto3.session.Session(
                aws_access_key_id=access_key_id or None,
                aws_secret_access_key=secret_access_key or None,
                region_name=region_name,
            )
            S3Client.s3_resource = session.resource("s3")
            S3Client.s3_client = session.client("s3")
        self.s3_resource = S3Client.s3_resource
        self.s3_client = S3Client.s3_client
