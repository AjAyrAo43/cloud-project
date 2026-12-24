# AWS deployment (EC2 + S3 + ECR + GitHub Actions)

1. Install & configure AWS CLI: `aws configure` (an IAM user with rights for S3, ECR, EC2, IAM).
2. Create an EC2 key pair in the console and note its name.
3. Run: `REGION=us-east-1 BUCKET=<globally-unique-name> ECR_REPO=vehicleproj KEY_NAME=<keypair> ./deploy/setup_aws.sh`
4. Create an IAM user for GitHub Actions with ECR push permissions (`AmazonEC2ContainerRegistryPowerUser`) and S3 access to the bucket; create an access key.
5. GitHub repo -> Settings -> Secrets and variables -> Actions, add:
   `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_DEFAULT_REGION`, `ECR_REPO`, `MODEL_BUCKET_NAME`, `MONGODB_URL`.
6. GitHub repo -> Settings -> Actions -> Runners -> New self-hosted runner (Linux x64); run the shown commands on the EC2 instance, then `sudo ./svc.sh install ubuntu && sudo ./svc.sh start`.
7. Push to `main`: the workflow builds the image, pushes to ECR and restarts the container on EC2.
8. Open `http://<EC2-public-IP>:5000`. Call `/train` once to train and push the model to S3.
9. MongoDB Atlas must allow the EC2 public IP (or 0.0.0.0/0).
