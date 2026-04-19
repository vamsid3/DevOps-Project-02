#!/bin/bash

################################################################################
# Infrastructure Destroy Script
# Safely removes all deployed infrastructure
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source utility functions
source "$SCRIPT_DIR/utils.sh"

cd "$PROJECT_ROOT"

################################################################################
# Confirmation and warnings
################################################################################
log_section "Infrastructure Destruction Warning"

cat << EOF

${RED}WARNING: This script will destroy ALL infrastructure created by this deployment:${NC}

  • VPCs and Subnets
  • EC2 Instances (Bastion, Auto Scaling Group)
  • Load Balancers and Target Groups
  • Internet Gateways and NAT Gateways
  • Security Groups
  • Transit Gateway
  • IAM Roles
  • S3 Buckets
  • CloudWatch Log Groups
  • And all associated resources

${YELLOW}This action CANNOT be undone!${NC}

EOF

# Double confirmation
log_warn "Please type 'destroy' to confirm infrastructure destruction:"
read -p "Confirm (destroy/cancel): " confirmation_1

if [ "$confirmation_1" != "destroy" ]; then
    log_info "Destruction cancelled"
    exit 0
fi

log_warn "Are you absolutely sure? Type 'yes' to proceed:"
read -p "Final confirmation (yes/no): " confirmation_2

if [ "$confirmation_2" != "yes" ]; then
    log_info "Destruction cancelled"
    exit 0
fi

################################################################################
# Pre-destruction checks
################################################################################
log_section "Pre-Destruction Checks"

log_info "Validating AWS credentials..."
validate_aws_credentials || {
    log_error "Failed to validate AWS credentials"
    exit 1
}

log_info "Checking Terraform files..."
if [ ! -f "terraform/terraform.tfstate" ]; then
    log_warn "Terraform state file not found"
    log_warn "Make sure you're in the correct directory"
    exit 1
fi

################################################################################
# Destroy infrastructure
################################################################################
log_section "Destroying Infrastructure"

log_info "Initializing Terraform..."
cd terraform
terraform init || exit 1

log_info "Starting infrastructure destruction..."
terraform destroy || {
    log_error "Failed to destroy infrastructure"
    exit 1
}

cd ..

################################################################################
# Cleanup
################################################################################
log_section "Cleanup"

log_info "Cleaning up local files..."

# Backup state files for reference
if [ -d "terraform/.terraform" ]; then
    log_info "Archiving Terraform state for reference..."
    tar -czf "terraform-state-backup-$(date +%Y%m%d-%H%M%S).tar.gz" terraform/.terraform terraform/terraform.tfstate* 2>/dev/null || true
fi

# Optional: Clean up all Terraform files
read -p "Remove local Terraform files? (yes/no): " cleanup_choice

if [ "$cleanup_choice" == "yes" ]; then
    cleanup_terraform
fi

################################################################################
# Destruction Summary
################################################################################
log_section "Infrastructure Destruction Complete"

cat << EOF

${GREEN}✓ All infrastructure has been destroyed${NC}

${BLUE}Next Steps:${NC}
  1. Verify all resources are deleted in AWS Console
  2. Check CloudFormation stacks (if any)
  3. Review AWS Billing to confirm no charges

${BLUE}If you need to redeploy:${NC}
  1. Update terraform/terraform.tfvars with new configuration
  2. Run: bash scripts/deploy.sh

${BLUE}Backup Information:${NC}
  • State backups: terraform-state-backup-*.tar.gz
  • Documentation: docs/

EOF

log_info "Destruction script completed successfully"
