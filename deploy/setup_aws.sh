#!/usr/bin/env bash
# Provisions S3 bucket, ECR repo, IAM role/instance profile, security group and EC2 instance.
# Prereqs: AWS CLI configured (aws configure) with admin-ish rights.
# Usage: REGION=us-east-1 BUCKET=my-unique-bucket ECR_REPO=vehicleproj KEY_NAME=my-keypair ./deploy/setup_aws.sh
set -euo pipefail
: "${REGION:?}" "${BUCKET:?}" "${ECR_REPO:?}" "${KEY_NAME:?}"
ROLE=vehicle-app-ec2-role
export AWS_DEFAULT_REGION=$REGION

# S3 (us-east-1 must not pass LocationConstraint)
if [ "$REGION" = "us-east-1" ]; then aws s3api create-bucket --bucket "$BUCKET"
else aws s3api create-bucket --bucket "$BUCKET" --create-bucket-configuration LocationConstraint="$REGION"; fi
aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

# ECR
aws ecr create-repository --repository-name "$ECR_REPO" >/dev/null

# IAM role for EC2: S3 access to the bucket + ECR pull
aws iam create-role --role-name $ROLE --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}' >/dev/null
aws iam attach-role-policy --role-name $ROLE --policy-arn arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly
aws iam put-role-policy --role-name $ROLE --policy-name model-bucket --policy-document "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"s3:*\",\"Resource\":[\"arn:aws:s3:::$BUCKET\",\"arn:aws:s3:::$BUCKET/*\"]}]}"
aws iam create-instance-profile --instance-profile-name $ROLE >/dev/null
aws iam add-role-to-instance-profile --instance-profile-name $ROLE --role-name $ROLE
sleep 10

# Security group: SSH from your IP only, app port 5000 open
MYIP=$(curl -s https://checkip.amazonaws.com)
SG=$(aws ec2 create-security-group --group-name vehicle-app-sg --description "vehicle app" --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id "$SG" --protocol tcp --port 22 --cidr "$MYIP/32"
aws ec2 authorize-security-group-ingress --group-id "$SG" --protocol tcp --port 5000 --cidr 0.0.0.0/0

# EC2: Ubuntu 22.04, Docker installed via user-data
AMI=$(aws ssm get-parameter --name /aws/service/canonical/ubuntu/server/22.04/stable/current/amd64/hvm/ebs-gp2/ami-id --query Parameter.Value --output text)
aws ec2 run-instances --image-id "$AMI" --instance-type "${INSTANCE_TYPE:-t3.small}" --key-name "$KEY_NAME" \
  --security-group-ids "$SG" --iam-instance-profile Name=$ROLE \
  --block-device-mappings 'DeviceName=/dev/sda1,Ebs={VolumeSize=20}' \
  --user-data '#!/bin/bash
apt-get update -y && apt-get install -y docker.io awscli
systemctl enable --now docker
usermod -aG docker ubuntu' \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=vehicle-app}]' \
  --query 'Instances[0].InstanceId' --output text
echo "Done. Next: SSH in, register a GitHub self-hosted runner, and add the GitHub secrets (see deploy/README.md)."
