# Deployment Guide

## Prerequisites

Before deploying the infrastructure, ensure you have:

1. **AWS Account**
   - Active AWS account with appropriate permissions
   - AWS credentials configured locally

2. **Tools Installation**
   - AWS CLI v2: https://aws.amazon.com/cli/
   - Terraform >= 1.0: https://www.terraform.io/downloads
   - Git: https://git-scm.com/
   - jq (JSON processor): https://stedolan.github.io/jq/
   - Bash shell (native on Linux/Mac, WSL on Windows)

3. **AWS IAM Permissions**
   - EC2, VPC, Auto Scaling
   - Load Balancing, Transit Gateway
   - CloudWatch, CloudWatch Logs
   - IAM roles and policies
   - S3 buckets
   - Systems Manager

4. **SSH Key Pair**
   - SSH key pair for EC2 access
   - Public key (.pub file)

## Step-by-Step Deployment

### Step 1: Clone the Repository

```bash
# Clone your repository (after pushing to GitHub)
git clone https://github.com/your-username/DevOps-Project-02.git
cd DevOps-Project-02
```

### Step 2: Generate SSH Key Pair (if not already done)

```bash
# Generate new key pair
ssh-keygen -t rsa -b 4096 -f ~/.ssh/devops-project-02 -N ""

# Display public key
cat ~/.ssh/devops-project-02.pub
```

### Step 3: Configure Terraform Variables

Edit `terraform/terraform.tfvars`:

```hcl
# AWS Region
aws_region = "us-east-1"

# Security - IMPORTANT: Update with your public key
public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAA... your-key-here"

# VPC Configuration
bastion_vpc_cidr = "192.168.0.0/16"
app_vpc_cidr     = "172.32.0.0/16"

# Security - Allow SSH from your IP (change from 0.0.0.0/0 for production)
allowed_ssh_cidr = ["YOUR_PUBLIC_IP/32"]

# Application Settings
app_repository = "https://github.com/your-username/your-app-repo.git"
app_branch     = "main"

# ASG Settings
asg_min_size         = 2
asg_max_size         = 4
asg_desired_capacity = 2
```

### Step 4: Create Golden AMI

```bash
# Make script executable
chmod +x scripts/golden-ami-setup.sh

# Create a temporary EC2 instance to use as base
# Option A: Launch an Amazon Linux 2 instance manually in AWS Console
#   - Use any instance type (t3.micro recommended)
#   - Note the instance ID

# Option B: Use AWS CLI to launch instance
INSTANCE_ID=$(aws ec2 run-instances \
  --image-id ami-0c55b159cbfafe1f0 \
  --instance-type t3.micro \
  --key-name your-key-pair \
  --query 'Instances[0].InstanceId' \
  --output text)

# Wait for instance to be running
aws ec2 wait instance-running --instance-ids $INSTANCE_ID

# Run Golden AMI creation script
bash scripts/golden-ami-setup.sh --instance-id $INSTANCE_ID --ami-name devops-project-02-golden-ami

# Output: AMI_ID (save this)
```

### Step 5: Update Terraform with AMI ID

Update `terraform/terraform.tfvars` or modify the data source in `terraform/asg.tf`:

```hcl
# In terraform/asg.tf, update the golden AMI filter if needed
# Or use -var flag during apply:
terraform apply -var="golden_ami_id=ami-xxxxxxxxx"
```

### Step 6: Initialize Terraform

```bash
cd terraform

# Initialize Terraform
terraform init

# (Optional) Validate configuration
terraform validate

# (Optional) Format configuration
terraform fmt -recursive
```

### Step 7: Plan Deployment

```bash
# Generate and review the plan
terraform plan -out=tfplan

# Review the output to ensure all resources are correct
```

### Step 8: Apply Deployment

```bash
# Apply the Terraform configuration
terraform apply tfplan

# Wait for deployment to complete (usually 5-10 minutes)
```

Or use the deployment script:

```bash
cd ..
bash scripts/deploy.sh --plan          # Review plan
bash scripts/deploy.sh --auto-approve  # Deploy automatically
```

### Step 9: Validate Deployment

```bash
# Run validation script
bash scripts/validate.sh

# Output includes:
# - VPC IDs
# - EC2 instance details
# - ALB DNS name
# - Target group health
# - Application URL
```

## Post-Deployment

### Access Your Application

```bash
# Get ALB DNS name
ALB_DNS=$(cd terraform && terraform output -raw alb_dns_name)

# Access in browser
echo "http://$ALB_DNS"

# Or use curl
curl "http://$ALB_DNS"
```

### SSH Access to Instances

```bash
# Method 1: SSH through Bastion Host
BASTION_IP=$(cd terraform && terraform output -raw bastion_host_public_ip)
INSTANCE_IP="172.32.1.10"  # Private IP of app server

ssh -J ec2-user@$BASTION_IP ec2-user@$INSTANCE_IP

# Method 2: AWS Session Manager (no SSH key required)
INSTANCE_ID="i-xxxxxxxxx"

aws ssm start-session --target $INSTANCE_ID --region us-east-1
```

### Monitor Infrastructure

```bash
# View CloudWatch logs
aws logs tail /aws/vpc/flowlogs/devops-project-02 --follow

# View Auto Scaling Group
aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names devops-project-02-asg \
  --region us-east-1

# View Load Balancer targets
aws elbv2 describe-target-health \
  --target-group-arn <target-group-arn> \
  --region us-east-1
```

## Troubleshooting

### Issue: Terraform plan fails

**Solution**:
```bash
# Ensure AWS credentials are configured
aws sts get-caller-identity

# Validate Terraform syntax
terraform validate

# Check AWS permissions
```

### Issue: AMI not found

**Solution**:
```bash
# List available AMIs
aws ec2 describe-images --owners self --query 'Images[*].[ImageId,Name]' --region us-east-1

# Ensure Golden AMI is available before deploying
```

### Issue: EC2 instances not becoming healthy

**Solution**:
```bash
# Check security group rules
aws ec2 describe-security-groups --group-ids <sg-id>

# Check instance logs
aws ssm start-session --target <instance-id>
# Then: sudo tail -f /var/log/httpd/error_log

# Check user data execution
sudo cat /var/log/cloud-init-output.log
```

### Issue: ALB not accessible

**Solution**:
```bash
# Check ALB status
aws elbv2 describe-load-balancers --region us-east-1

# Check target group health
aws elbv2 describe-target-health --target-group-arn <arn>

# Check security groups
aws ec2 describe-security-groups --group-ids <alb-sg-id>

# Check internet connectivity
curl -v http://<alb-dns-name>/
```

## Cleanup

### Destroy Infrastructure

```bash
# Method 1: Use destroy script
bash scripts/destroy.sh

# Method 2: Manual Terraform destroy
cd terraform
terraform destroy

# Confirm when prompted
```

### Important Notes

- Destroying will remove all resources
- Ensure data is backed up before destroying
- S3 buckets must be empty before Terraform can delete them
- Check AWS Console to verify all resources are removed

## Scaling Configuration

### Manual Scaling

```bash
# Increase desired capacity
aws autoscaling set-desired-capacity \
  --auto-scaling-group-name devops-project-02-asg \
  --desired-capacity 3 \
  --region us-east-1

# Check scaling activity
aws autoscaling describe-scaling-activities \
  --auto-scaling-group-name devops-project-02-asg \
  --region us-east-1
```

### Monitoring Scaling

```bash
# View scaling policies
aws autoscaling describe-policies \
  --auto-scaling-group-name devops-project-02-asg \
  --region us-east-1

# View CloudWatch alarms
aws cloudwatch describe-alarms \
  --alarm-name-prefix devops-project-02 \
  --region us-east-1
```

## Advanced Configuration

### Custom Domain with Route53

```bash
# If you have a Route53 hosted zone:
aws route53 change-resource-record-sets \
  --hosted-zone-id <zone-id> \
  --change-batch '{
    "Changes": [{
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "app.yourdomain.com",
        "Type": "CNAME",
        "TTL": 300,
        "ResourceRecords": [{"Value": "'$ALB_DNS'"}]
      }
    }]
  }'
```

### Enable HTTPS

```bash
# Create SSL certificate in ACM
aws acm request-certificate \
  --domain-name app.yourdomain.com \
  --region us-east-1

# Update ALB listener in Terraform
# - Add HTTPS listener (port 443)
# - Attach SSL certificate
```

## Performance Optimization

### Useful Links

- [AWS Auto Scaling Best Practices](https://docs.aws.amazon.com/autoscaling/ec2/userguide/as-best-practices.html)
- [ALB Documentation](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/)
- [CloudWatch Best Practices](https://docs.aws.amazon.com/AmazonCloudWatch/latest/monitoring/Best_Practice_Recommended_Alarms_AWS_Services.html)

### Monitoring Commands

```bash
# Get real-time metrics
aws cloudwatch get-metric-statistics \
  --namespace AWS/EC2 \
  --metric-name CPUUtilization \
  --dimensions Name=AutoScalingGroupName,Value=devops-project-02-asg \
  --start-time $(date -u -d '10 minutes ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 300 \
  --statistics Average \
  --region us-east-1
```

---

**Last Updated**: April 2026
**Version**: 1.0
