#!/bin/bash

################################################################################
# Utility Functions Script
# Common functions used across all deployment scripts
################################################################################

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_section() {
    echo -e "${BLUE}================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}================================${NC}"
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check if all required commands exist
check_requirements() {
    local missing_commands=()
    
    for cmd in "$@"; do
        if ! command_exists "$cmd"; then
            missing_commands+=("$cmd")
        fi
    done
    
    if [ ${#missing_commands[@]} -gt 0 ]; then
        log_error "Missing required commands: ${missing_commands[*]}"
        return 1
    fi
    
    return 0
}

# Check if file exists
file_exists() {
    [ -f "$1" ]
}

# Check if directory exists
dir_exists() {
    [ -d "$1" ]
}

# Validate AWS credentials
validate_aws_credentials() {
    if ! aws sts get-caller-identity >/dev/null 2>&1; then
        log_error "AWS credentials not configured or invalid"
        return 1
    fi
    
    local account_id=$(aws sts get-caller-identity --query Account --output text)
    local user_arn=$(aws sts get-caller-identity --query Arn --output text)
    
    log_info "AWS Account ID: $account_id"
    log_info "AWS User ARN: $user_arn"
    return 0
}

# Get AWS region from Terraform
get_terraform_region() {
    if file_exists "terraform/terraform.tfvars"; then
        grep "^aws_region" terraform/terraform.tfvars | cut -d'"' -f2
    else
        echo "us-east-1"
    fi
}

# Get Terraform output value
get_terraform_output() {
    local output_name="$1"
    
    if [ ! -f "terraform/terraform.tfstate" ]; then
        log_error "Terraform state file not found"
        return 1
    fi
    
    terraform -chdir=terraform output -raw "$output_name" 2>/dev/null
}

# Initialize Terraform
terraform_init() {
    log_info "Initializing Terraform..."
    cd terraform
    terraform init || return 1
    cd ..
    log_info "Terraform initialized successfully"
}

# Validate Terraform configuration
terraform_validate() {
    log_info "Validating Terraform configuration..."
    cd terraform
    terraform validate || return 1
    cd ..
    log_info "Terraform configuration is valid"
}

# Format Terraform files
terraform_fmt() {
    log_info "Formatting Terraform files..."
    cd terraform
    terraform fmt -recursive || return 1
    cd ..
    log_info "Terraform files formatted successfully"
}

# Plan Terraform deployment
terraform_plan() {
    log_info "Planning Terraform deployment..."
    cd terraform
    terraform plan -out=tfplan || return 1
    cd ..
    log_info "Terraform plan created successfully"
}

# Apply Terraform deployment
terraform_apply() {
    log_info "Applying Terraform configuration..."
    cd terraform
    terraform apply tfplan || return 1
    cd ..
    log_info "Terraform applied successfully"
}

# Destroy Terraform infrastructure
terraform_destroy() {
    log_warn "This will destroy all infrastructure created by Terraform"
    read -p "Are you sure? (yes/no): " confirmation
    
    if [ "$confirmation" != "yes" ]; then
        log_info "Destroy cancelled"
        return 0
    fi
    
    log_info "Destroying Terraform infrastructure..."
    cd terraform
    terraform destroy || return 1
    cd ..
    log_info "Infrastructure destroyed successfully"
}

# Export Terraform outputs to environment variables
export_terraform_outputs() {
    log_info "Exporting Terraform outputs..."
    
    cd terraform
    
    local outputs=$(terraform output -json 2>/dev/null)
    if [ $? -eq 0 ]; then
        # Export all outputs as environment variables
        echo "$outputs" | jq -r 'to_entries[] | "export TF_\(.key | ascii_upcase)=\(.value.value)"' | while read export_cmd; do
            eval "$export_cmd"
        done
        log_info "Terraform outputs exported successfully"
    else
        log_warn "No Terraform outputs found"
    fi
    
    cd ..
}

# Wait for EC2 instances to be running
wait_for_instances() {
    local instance_ids="$1"
    local max_wait_time="${2:-600}" # Default 10 minutes
    
    log_info "Waiting for instances to be running: $instance_ids"
    
    aws ec2 wait instance-running --instance-ids $instance_ids --max-attempts $((max_wait_time / 15))
    
    if [ $? -eq 0 ]; then
        log_info "All instances are now running"
        return 0
    else
        log_error "Timeout waiting for instances to be running"
        return 1
    fi
}

# Wait for ALB target group to be healthy
wait_for_targets_healthy() {
    local target_group_arn="$1"
    local region="${2:-us-east-1}"
    local timeout="${3:-600}" # Default 10 minutes
    
    log_info "Waiting for ALB targets to become healthy..."
    
    local elapsed=0
    local interval=15
    
    while [ $elapsed -lt $timeout ]; do
        local healthy_count=$(aws elbv2 describe-target-health \
            --target-group-arn "$target_group_arn" \
            --region "$region" \
            --query "TargetHealthDescriptions[?TargetHealth.State=='healthy'] | length(@)" \
            --output text 2>/dev/null)
        
        if [ "$healthy_count" -gt 0 ]; then
            log_info "Found $healthy_count healthy targets"
            return 0
        fi
        
        log_info "Waiting for targets to be healthy... ($elapsed/$timeout seconds)"
        sleep $interval
        elapsed=$((elapsed + interval))
    done
    
    log_error "Timeout waiting for targets to be healthy"
    return 1
}

# Get ALB DNS name
get_alb_dns_name() {
    local region="${1:-us-east-1}"
    
    aws elbv2 describe-load-balancers \
        --region "$region" \
        --query "LoadBalancers[?contains(LoadBalancerName, 'devops-project-02')] | [0].DNSName" \
        --output text 2>/dev/null
}

# Validate infrastructure is healthy
validate_infrastructure() {
    log_section "Validating Infrastructure"
    
    # Check if all resources are created
    local alb_dns=$(get_alb_dns_name)
    
    if [ -z "$alb_dns" ] || [ "$alb_dns" == "None" ]; then
        log_error "ALB not found or not ready"
        return 1
    fi
    
    log_info "ALB DNS Name: $alb_dns"
    
    # Test ALB accessibility
    log_info "Testing ALB connectivity..."
    if curl -s --connect-timeout 5 "http://$alb_dns" > /dev/null; then
        log_info "ALB is accessible and responding"
        return 0
    else
        log_warn "ALB is not responding yet (may still be initializing)"
        return 0
    fi
}

# Clean up Terraform files
cleanup_terraform() {
    log_warn "Cleaning up Terraform files..."
    
    cd terraform
    rm -rf .terraform
    rm -f .terraform.lock.hcl
    rm -f tfplan
    cd ..
    
    log_info "Terraform files cleaned up"
}

export -f log_info log_warn log_error log_section
export -f command_exists check_requirements file_exists dir_exists
export -f validate_aws_credentials get_terraform_region get_terraform_output
export -f terraform_init terraform_validate terraform_fmt terraform_plan terraform_apply
export -f terraform_destroy export_terraform_outputs
export -f wait_for_instances wait_for_targets_healthy get_alb_dns_name
export -f validate_infrastructure cleanup_terraform
