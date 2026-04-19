#!/bin/bash

################################################################################
# Main Deployment Script
# Orchestrates the entire deployment process
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source utility functions
source "$SCRIPT_DIR/utils.sh"

################################################################################
# Usage function
################################################################################
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

OPTIONS:
    -p, --plan                  Plan deployment only (terraform plan)
    -a, --auto-approve          Apply without approval prompt
    -r, --refresh               Refresh Terraform state
    -f, --format                Format Terraform files
    -v, --validate              Validate Terraform configuration
    -h, --help                  Display this help message

Example:
    $0 --plan                   # Show what will be deployed
    $0 --auto-approve           # Deploy without prompts

EOF
    exit 1
}

################################################################################
# Parse command line arguments
################################################################################
PLAN_ONLY=false
AUTO_APPROVE=false
REFRESH=false
FORMAT=false
VALIDATE=false

while [[ $# -gt 0 ]]; do
    case $1 in
        -p|--plan)
            PLAN_ONLY=true
            shift
            ;;
        -a|--auto-approve)
            AUTO_APPROVE=true
            shift
            ;;
        -r|--refresh)
            REFRESH=true
            shift
            ;;
        -f|--format)
            FORMAT=true
            shift
            ;;
        -v|--validate)
            VALIDATE=true
            shift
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

cd "$PROJECT_ROOT"

################################################################################
# Pre-deployment checks
################################################################################
log_section "Pre-Deployment Checks"

log_info "Checking required commands..."
check_requirements aws terraform jq curl || {
    log_error "Missing required commands. Please install: aws, terraform, jq, curl"
    exit 1
}

log_info "Validating AWS credentials..."
validate_aws_credentials || {
    log_error "Failed to validate AWS credentials"
    exit 1
}

log_info "Checking project structure..."
if [ ! -f "terraform/terraform.tfvars" ]; then
    log_error "terraform/terraform.tfvars not found"
    log_error "Please configure Terraform variables first"
    exit 1
fi

log_info "Checking AWS region configuration..."
AWS_REGION=$(get_terraform_region)
log_info "AWS Region: $AWS_REGION"

################################################################################
# Format Terraform files if requested
################################################################################
if [ "$FORMAT" = true ]; then
    log_section "Formatting Terraform Files"
    terraform_fmt || {
        log_error "Failed to format Terraform files"
        exit 1
    }
fi

################################################################################
# Validate Terraform configuration
################################################################################
if [ "$VALIDATE" = true ]; then
    log_section "Validating Terraform Configuration"
    terraform_init || exit 1
    terraform_validate || {
        log_error "Terraform validation failed"
        exit 1
    }
fi

################################################################################
# Initialize Terraform
################################################################################
log_section "Initializing Terraform"
terraform_init || {
    log_error "Failed to initialize Terraform"
    exit 1
}

################################################################################
# Refresh state if requested
################################################################################
if [ "$REFRESH" = true ]; then
    log_section "Refreshing Terraform State"
    log_info "Refreshing Terraform state..."
    cd terraform
    terraform refresh || exit 1
    cd ..
fi

################################################################################
# Plan Terraform deployment
################################################################################
log_section "Planning Terraform Deployment"
terraform_plan || {
    log_error "Failed to plan Terraform deployment"
    exit 1
}

# Show plan summary
log_info "Terraform plan created successfully"
log_info "Review the plan above and confirm to proceed"

if [ "$PLAN_ONLY" = true ]; then
    log_info "Plan-only mode: exiting without applying changes"
    exit 0
fi

################################################################################
# Apply Terraform deployment
################################################################################
if [ "$AUTO_APPROVE" != true ]; then
    log_section "Deployment Confirmation"
    read -p "Do you want to apply these changes? (yes/no): " confirmation
    
    if [ "$confirmation" != "yes" ]; then
        log_info "Deployment cancelled"
        exit 0
    fi
fi

log_section "Applying Terraform Configuration"
terraform_apply || {
    log_error "Failed to apply Terraform configuration"
    exit 1
}

################################################################################
# Post-deployment tasks
################################################################################
log_section "Post-Deployment Setup"

log_info "Exporting Terraform outputs..."
export_terraform_outputs

log_info "Retrieving deployment information..."
ALB_DNS=$(get_alb_dns_name "$AWS_REGION")
BASTION_IP=$(cd terraform && terraform output -raw bastion_host_public_ip 2>/dev/null || echo "N/A")
ASG_NAME=$(cd terraform && terraform output -raw asg_name 2>/dev/null || echo "N/A")
APP_URL="http://$ALB_DNS"

################################################################################
# Validation
################################################################################
log_section "Validating Deployment"

log_info "Waiting for infrastructure to stabilize..."
sleep 30

validate_infrastructure || {
    log_warn "Infrastructure validation had issues, but deployment completed"
}

################################################################################
# Deployment Summary
################################################################################
log_section "Deployment Completed Successfully!"

cat << EOF

${GREEN}============================================${NC}
${GREEN}Deployment Summary${NC}
${GREEN}============================================${NC}

${BLUE}Infrastructure Details:${NC}
  • AWS Region: $AWS_REGION
  • ALB DNS Name: $ALB_DNS
  • Application URL: $APP_URL
  • Bastion Host IP: $BASTION_IP
  • Auto Scaling Group: $ASG_NAME

${BLUE}Next Steps:${NC}
  1. Wait 2-3 minutes for instances to become healthy
  2. Access your application: $APP_URL
  3. SSH to instances via Bastion:
     ssh -J ec2-user@$BASTION_IP ec2-user@<private-ip>
  4. Access via AWS Session Manager:
     aws ssm start-session --target <instance-id> --region $AWS_REGION

${BLUE}Useful Commands:${NC}
  • Validate infrastructure: bash scripts/validate.sh
  • View logs: tail -f terraform/terraform.log
  • Destroy infrastructure: bash scripts/destroy.sh

${BLUE}Documentation:${NC}
  • Architecture: docs/ARCHITECTURE.md
  • Deployment Guide: docs/DEPLOYMENT_GUIDE.md
  • Troubleshooting: docs/TROUBLESHOOTING.md

${GREEN}============================================${NC}

EOF

log_info "Deployment script completed successfully"
