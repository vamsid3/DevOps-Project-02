# Prerequisites

## System Requirements

### Operating System
- **Linux**: Ubuntu 20.04+, CentOS 7+, Amazon Linux 2
- **macOS**: macOS 10.14 or later
- **Windows**: Windows 10/11 with WSL 2 or Git Bash

### Minimum Hardware
- CPU: 2 cores
- RAM: 4 GB
- Disk: 2 GB free space (for tools)
- Network: Stable internet connection

## Required Software

### AWS CLI v2

**Installation**:

Linux/Mac:
```bash
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install
```

macOS (using Homebrew):
```bash
brew install awscli
```

Windows:
```bash
# Download MSI installer from AWS
https://aws.amazon.com/cli/
```

**Verify Installation**:
```bash
aws --version
# Output: aws-cli/2.x.x ...
```

### Terraform

**Installation**:

Linux:
```bash
wget https://releases.hashicorp.com/terraform/1.6.0/terraform_1.6.0_linux_amd64.zip
unzip terraform_1.6.0_linux_amd64.zip
sudo mv terraform /usr/local/bin/
```

macOS (using Homebrew):
```bash
brew install terraform
```

Windows (using Chocolatey):
```powershell
choco install terraform
```

**Verify Installation**:
```bash
terraform --version
# Output: Terraform v1.6.0 on ...
```

### Git

**Installation**:

Ubuntu/Debian:
```bash
sudo apt-get update
sudo apt-get install git
```

CentOS/RHEL:
```bash
sudo yum install git
```

macOS:
```bash
brew install git
```

Windows:
Download from https://git-scm.com/

**Verify Installation**:
```bash
git --version
# Output: git version 2.x.x
```

### jq (JSON Processor)

**Installation**:

Ubuntu/Debian:
```bash
sudo apt-get install jq
```

CentOS/RHEL:
```bash
sudo yum install jq
```

macOS:
```bash
brew install jq
```

Windows (using Chocolatey):
```powershell
choco install jq
```

**Verify Installation**:
```bash
jq --version
# Output: jq-x.x.x
```

### Bash

- Linux and macOS: Pre-installed
- Windows: Use WSL 2 or Git Bash

## AWS Account Setup

### 1. Create AWS Account

If you don't have an AWS account:
1. Go to https://aws.amazon.com/
2. Click "Create an AWS Account"
3. Follow the registration steps
4. Verify email and set up payment method

### 2. Create IAM User (Recommended)

For security, create an IAM user instead of using root account:

```bash
# Using AWS Console:
# 1. Go to IAM Dashboard
# 2. Click "Users" → "Create user"
# 3. Username: "devops-user"
# 4. Attach policy: "AdministratorAccess" (for testing) or specific policies
# 5. Create access key and download CSV
```

### 3. Configure AWS Credentials

```bash
# Configure using AWS CLI
aws configure

# Enter:
# AWS Access Key ID: [from IAM user]
# AWS Secret Access Key: [from IAM user]
# Default region: us-east-1
# Default output format: json
```

Or edit `~/.aws/credentials`:
```ini
[default]
aws_access_key_id = AKIAIOSFODNN7EXAMPLE
aws_secret_access_key = wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY
```

**Verify Setup**:
```bash
aws sts get-caller-identity
# Output should show your AWS account ID
```

### 4. Set AWS Region

```bash
# Set default region
export AWS_DEFAULT_REGION=us-east-1

# Or add to ~/.bashrc or ~/.zshrc
echo 'export AWS_DEFAULT_REGION=us-east-1' >> ~/.bashrc
```

## IAM Permissions

The IAM user needs permissions for:

- **EC2**: CreateInstances, DescribeInstances, TerminateInstances, etc.
- **VPC**: CreateVpc, CreateSubnet, CreateSecurityGroup, etc.
- **Auto Scaling**: CreateAutoScalingGroup, UpdateAutoScalingGroup, etc.
- **Elastic Load Balancing**: CreateLoadBalancer, DescribeTargetGroups, etc.
- **IAM**: CreateRole, AttachRolePolicy, CreateInstanceProfile, etc.
- **CloudWatch**: CreateLogGroup, CreateAlarm, etc.
- **S3**: CreateBucket, PutObject, GetObject, etc.
- **Systems Manager**: DescribeInstances (for Session Manager)
- **Transit Gateway**: DescribeTransitGateways, etc.

**Minimal Required Policies**:
1. `AmazonEC2FullAccess`
2. `ElasticLoadBalancingFullAccess`
3. `IAMFullAccess`
4. `CloudWatchLogsFullAccess`
5. `AmazonS3FullAccess`
6. `AWSAutoScalingFullAccess`

Or attach a custom policy with specific permissions.

## SSH Key Pair Setup

### Generate SSH Key

```bash
# Generate 4096-bit RSA key
ssh-keygen -t rsa -b 4096 -f ~/.ssh/devops-project-02 -N ""

# Output:
# - ~/.ssh/devops-project-02 (private key)
# - ~/.ssh/devops-project-02.pub (public key)

# Set proper permissions
chmod 400 ~/.ssh/devops-project-02
```

### Display Public Key

```bash
# Display public key for terraform.tfvars
cat ~/.ssh/devops-project-02.pub

# Example output:
# ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC... user@hostname
```

### AWS Key Pair (Alternative)

```bash
# Create key pair in AWS
aws ec2 create-key-pair --key-name devops-project-02-key \
  --query 'KeyMaterial' --output text > ~/.ssh/devops-project-02-key.pem

# Set permissions
chmod 400 ~/.ssh/devops-project-02-key.pem
```

## GitHub Account Setup

### 1. Create GitHub Account

If you don't have one:
1. Go to https://github.com/
2. Click "Sign up"
3. Complete registration

### 2. Generate SSH Key for GitHub

```bash
# Generate key for GitHub
ssh-keygen -t ed25519 -C "your-email@example.com" -f ~/.ssh/github

# Add to SSH agent
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/github

# Display public key
cat ~/.ssh/github.pub
```

### 3. Add SSH Key to GitHub

1. Go to GitHub Settings → SSH and GPG keys
2. Click "New SSH key"
3. Paste your public key from `cat ~/.ssh/github.pub`
4. Give it a title (e.g., "DevOps Project")

### 4. Create GitHub Repository

1. Go to https://github.com/new
2. Repository name: `DevOps-Project-02`
3. Choose visibility (Public/Private)
4. Do NOT initialize with README (we have one)
5. Create repository
6. Note the repository URL

## Pre-Deployment Checklist

- [ ] AWS Account created and verified
- [ ] IAM user created with necessary permissions
- [ ] AWS CLI installed and configured
- [ ] Terraform installed (v1.0+)
- [ ] Git installed and configured
- [ ] jq installed
- [ ] SSH key pair generated
- [ ] AWS credentials configured
- [ ] GitHub account created
- [ ] GitHub repository created
- [ ] Public key content available for terraform.tfvars
- [ ] AWS region selected (e.g., us-east-1)
- [ ] Project directory cloned/prepared

## Environment Variables (Optional)

```bash
# Add to ~/.bashrc or ~/.zshrc for persistent configuration

# AWS
export AWS_DEFAULT_REGION=us-east-1
export AWS_PROFILE=default

# SSH
export SSH_KEY_PATH=~/.ssh/devops-project-02

# Project
export DEVOPS_PROJECT_HOME=~/DevOps-Project-02
```

## Verification Steps

```bash
# Verify all tools are installed and working

echo "=== Checking AWS CLI ==="
aws --version

echo "=== Checking Terraform ==="
terraform --version

echo "=== Checking Git ==="
git --version

echo "=== Checking jq ==="
jq --version

echo "=== Checking AWS Credentials ==="
aws sts get-caller-identity

echo "=== Checking SSH Key ==="
ls -la ~/.ssh/devops-project-02*

echo "=== All checks complete ==="
```

## Common Issues

### Issue: AWS credentials not found
**Solution**:
```bash
aws configure
# Enter your AWS Access Key ID and Secret Access Key
```

### Issue: Terraform not in PATH
**Solution**:
```bash
# Add to PATH
export PATH="$PATH:/usr/local/bin"

# Make permanent in ~/.bashrc or ~/.zshrc
echo 'export PATH="$PATH:/usr/local/bin"' >> ~/.bashrc
```

### Issue: SSH key permission denied
**Solution**:
```bash
chmod 400 ~/.ssh/devops-project-02
# Verify permissions
ls -la ~/.ssh/devops-project-02
# Should show: -r--------
```

### Issue: Git not configured
**Solution**:
```bash
git config --global user.name "Your Name"
git config --global user.email "your-email@example.com"
```

---

**Last Updated**: April 2026
