#!/bin/bash

################################################################################
# Golden AMI Creation Script
# This script creates a custom AMI with pre-installed dependencies
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="${SCRIPT_DIR}/golden-ami-setup.log"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

################################################################################
# Usage function
################################################################################
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

OPTIONS:
    -i, --instance-id <id>      EC2 Instance ID to use for Golden AMI
    -n, --ami-name <name>       Name for the Golden AMI (default: devops-project-02-golden-ami-<date>)
    -d, --description <desc>    Description for the Golden AMI
    -h, --help                  Display this help message

Example:
    $0 --instance-id i-0123456789abcdef0 --ami-name my-golden-ami

EOF
    exit 1
}

################################################################################
# Parse command line arguments
################################################################################
INSTANCE_ID=""
AMI_NAME=""
AMI_DESCRIPTION="DevOps Project 02 Golden AMI with Apache, CloudWatch Agent, and SSM Agent"

while [[ $# -gt 0 ]]; do
    case $1 in
        -i|--instance-id)
            INSTANCE_ID="$2"
            shift 2
            ;;
        -n|--ami-name)
            AMI_NAME="$2"
            shift 2
            ;;
        -d|--description)
            AMI_DESCRIPTION="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            log_error "Unknown option: $1"
            usage
            ;;
    esac
done

# Set default AMI name if not provided
if [ -z "$AMI_NAME" ]; then
    AMI_NAME="devops-project-02-golden-ami-$(date +%Y%m%d-%H%M%S)"
fi

# Validate inputs
if [ -z "$INSTANCE_ID" ]; then
    log_error "Instance ID is required"
    usage
fi

log_info "Starting Golden AMI creation process"
log_info "Instance ID: $INSTANCE_ID"
log_info "AMI Name: $AMI_NAME"
log_info "Log file: $LOG_FILE"

################################################################################
# Step 1: Update system
################################################################################
log_info "Step 1/6: Updating system packages..."
sudo yum update -y >> "$LOG_FILE" 2>&1 || {
    log_error "Failed to update system packages"
    exit 1
}
log_info "System packages updated successfully"

################################################################################
# Step 2: Install Apache Web Server
################################################################################
log_info "Step 2/6: Installing Apache Web Server..."
sudo yum install -y httpd >> "$LOG_FILE" 2>&1 || {
    log_error "Failed to install Apache"
    exit 1
}
sudo systemctl start httpd
sudo systemctl enable httpd
log_info "Apache Web Server installed and enabled"

################################################################################
# Step 3: Install Git
################################################################################
log_info "Step 3/6: Installing Git..."
sudo yum install -y git >> "$LOG_FILE" 2>&1 || {
    log_error "Failed to install Git"
    exit 1
}
log_info "Git installed successfully"

################################################################################
# Step 4: Install CloudWatch Agent
################################################################################
log_info "Step 4/6: Installing CloudWatch Agent..."
cd /tmp
wget https://s3.amazonaws.com/amazoncloudwatch-agent/amazon_linux/amd64/latest/amazon-cloudwatch-agent.rpm >> "$LOG_FILE" 2>&1 || {
    log_error "Failed to download CloudWatch Agent"
    exit 1
}
sudo rpm -U ./amazon-cloudwatch-agent.rpm >> "$LOG_FILE" 2>&1 || {
    log_error "Failed to install CloudWatch Agent"
    exit 1
}
log_info "CloudWatch Agent installed successfully"

################################################################################
# Step 5: Install AWS SSM Agent
################################################################################
log_info "Step 5/6: Installing AWS Systems Manager Agent..."
sudo yum install -y amazon-ssm-agent >> "$LOG_FILE" 2>&1 || {
    log_error "Failed to install SSM Agent"
    exit 1
}
sudo systemctl start amazon-ssm-agent
sudo systemctl enable amazon-ssm-agent
log_info "AWS SSM Agent installed and enabled"

################################################################################
# Step 6: Create Golden AMI
################################################################################
log_info "Step 6/6: Creating Golden AMI from instance..."

# Get AWS region
REGION=$(aws ec2 describe-instances --instance-ids "$INSTANCE_ID" --query 'Reservations[0].Instances[0].Placement.AvailabilityZone' --output text | sed 's/[a-z]$//')

if [ -z "$REGION" ]; then
    log_error "Failed to determine AWS region"
    exit 1
fi

log_info "AWS Region: $REGION"

# Create AMI
AMI_ID=$(aws ec2 create-image \
    --instance-id "$INSTANCE_ID" \
    --name "$AMI_NAME" \
    --description "$AMI_DESCRIPTION" \
    --region "$REGION" \
    --no-reboot \
    --output text)

if [ -z "$AMI_ID" ]; then
    log_error "Failed to create AMI"
    exit 1
fi

log_info "Golden AMI created successfully"
log_info "AMI ID: $AMI_ID"
log_info "AMI Name: $AMI_NAME"

# Wait for AMI to become available
log_info "Waiting for AMI to become available..."
aws ec2 wait image-available --image-ids "$AMI_ID" --region "$REGION" >> "$LOG_FILE" 2>&1

log_info "AMI is now available and ready to use"

################################################################################
# Summary
################################################################################
log_info "============================================"
log_info "Golden AMI Creation Completed Successfully!"
log_info "============================================"
log_info "AMI ID: $AMI_ID"
log_info "AMI Name: $AMI_NAME"
log_info "Region: $REGION"
log_info "============================================"
log_info ""
log_info "The Golden AMI includes:"
log_info "  ✓ Latest system packages"
log_info "  ✓ Apache Web Server (httpd)"
log_info "  ✓ Git"
log_info "  ✓ CloudWatch Agent"
log_info "  ✓ AWS Systems Manager (SSM) Agent"
log_info ""
log_info "Next steps:"
log_info "1. Update terraform.tfvars with the AMI ID"
log_info "2. Configure Terraform variables"
log_info "3. Run: terraform init && terraform plan && terraform apply"
log_info "============================================"

echo "$AMI_ID"
