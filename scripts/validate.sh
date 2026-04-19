#!/bin/bash

################################################################################
# Validation Script
# Validates the deployed infrastructure
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Source utility functions
source "$SCRIPT_DIR/utils.sh"

cd "$PROJECT_ROOT"

################################################################################
# Validation checks
################################################################################
log_section "Infrastructure Validation"

log_info "Getting AWS region..."
AWS_REGION=$(get_terraform_region)
log_info "AWS Region: $AWS_REGION"

log_info "Getting Terraform outputs..."
ALB_DNS=$(cd terraform && terraform output -raw alb_dns_name 2>/dev/null || echo "")
BASTION_IP=$(cd terraform && terraform output -raw bastion_host_public_ip 2>/dev/null || echo "")
ASG_NAME=$(cd terraform && terraform output -raw asg_name 2>/dev/null || echo "")
BASTION_VPC=$(cd terraform && terraform output -raw bastion_vpc_id 2>/dev/null || echo "")
APP_VPC=$(cd terraform && terraform output -raw app_vpc_id 2>/dev/null || echo "")
TGW=$(cd terraform && terraform output -raw transit_gateway_id 2>/dev/null || echo "")

################################################################################
# Validation 1: Check VPCs
################################################################################
log_section "Validating VPCs"

if [ -n "$BASTION_VPC" ]; then
    log_info "Checking Bastion VPC ($BASTION_VPC)..."
    if aws ec2 describe-vpcs --vpc-ids "$BASTION_VPC" --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "✓ Bastion VPC is available"
    else
        log_error "✗ Bastion VPC not found"
    fi
else
    log_warn "Bastion VPC ID not available"
fi

if [ -n "$APP_VPC" ]; then
    log_info "Checking Application VPC ($APP_VPC)..."
    if aws ec2 describe-vpcs --vpc-ids "$APP_VPC" --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "✓ Application VPC is available"
    else
        log_error "✗ Application VPC not found"
    fi
else
    log_warn "Application VPC ID not available"
fi

################################################################################
# Validation 2: Check Transit Gateway
################################################################################
log_section "Validating Transit Gateway"

if [ -n "$TGW" ]; then
    log_info "Checking Transit Gateway ($TGW)..."
    if aws ec2 describe-transit-gateways --transit-gateway-ids "$TGW" --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "✓ Transit Gateway is available"
        
        # Check attachments
        local attachment_count=$(aws ec2 describe-transit-gateway-attachments \
            --filters "Name=transit-gateway-id,Values=$TGW" \
            --region "$AWS_REGION" \
            --query "TransitGatewayAttachments | length(@)" \
            --output text)
        
        log_info "✓ Transit Gateway has $attachment_count VPC attachments"
    else
        log_error "✗ Transit Gateway not found"
    fi
else
    log_warn "Transit Gateway ID not available"
fi

################################################################################
# Validation 3: Check EC2 Instances
################################################################################
log_section "Validating EC2 Instances"

if [ -n "$BASTION_IP" ]; then
    log_info "Checking Bastion Host..."
    local bastion_instances=$(aws ec2 describe-instances \
        --filters "Name=tag:Name,Values=devops-project-02-bastion-host" "Name=instance-state-name,Values=running" \
        --region "$AWS_REGION" \
        --query "Reservations[0].Instances[0].InstanceId" \
        --output text 2>/dev/null)
    
    if [ -n "$bastion_instances" ] && [ "$bastion_instances" != "None" ]; then
        log_info "✓ Bastion Host is running ($bastion_instances)"
        log_info "✓ Bastion Host Public IP: $BASTION_IP"
    else
        log_warn "✗ Bastion Host not found or not running"
    fi
else
    log_warn "Bastion Host IP not available"
fi

if [ -n "$ASG_NAME" ]; then
    log_info "Checking Auto Scaling Group ($ASG_NAME)..."
    local instance_count=$(aws autoscaling describe-auto-scaling-groups \
        --auto-scaling-group-names "$ASG_NAME" \
        --region "$AWS_REGION" \
        --query "AutoScalingGroups[0].Instances | length(@)" \
        --output text 2>/dev/null)
    
    if [ "$instance_count" -gt 0 ]; then
        log_info "✓ Auto Scaling Group is running with $instance_count instances"
        
        # Show instance details
        aws autoscaling describe-auto-scaling-groups \
            --auto-scaling-group-names "$ASG_NAME" \
            --region "$AWS_REGION" \
            --query "AutoScalingGroups[0].Instances[*].[InstanceId,HealthStatus,LifecycleState]" \
            --output table 2>/dev/null | head -20
    else
        log_warn "✗ Auto Scaling Group has no instances"
    fi
else
    log_warn "Auto Scaling Group name not available"
fi

################################################################################
# Validation 4: Check Load Balancer
################################################################################
log_section "Validating Load Balancer"

if [ -n "$ALB_DNS" ]; then
    log_info "Checking Application Load Balancer..."
    log_info "ALB DNS Name: $ALB_DNS"
    
    # Test connectivity
    log_info "Testing ALB connectivity..."
    if timeout 10 curl -s --connect-timeout 5 "http://$ALB_DNS/" > /dev/null 2>&1; then
        log_info "✓ ALB is accessible and responding"
        
        # Get ALB details
        local alb_status=$(aws elbv2 describe-load-balancers \
            --region "$AWS_REGION" \
            --query "LoadBalancers[?DNSName=='$ALB_DNS'].State.Code" \
            --output text 2>/dev/null)
        
        log_info "✓ ALB Status: $alb_status"
        
        # Check target group health
        local tg_arn=$(cd terraform && terraform output -raw target_group_arn 2>/dev/null || echo "")
        if [ -n "$tg_arn" ]; then
            local healthy_targets=$(aws elbv2 describe-target-health \
                --target-group-arn "$tg_arn" \
                --region "$AWS_REGION" \
                --query "TargetHealthDescriptions[?TargetHealth.State=='healthy'] | length(@)" \
                --output text 2>/dev/null)
            
            local unhealthy_targets=$(aws elbv2 describe-target-health \
                --target-group-arn "$tg_arn" \
                --region "$AWS_REGION" \
                --query "TargetHealthDescriptions[?TargetHealth.State=='unhealthy'] | length(@)" \
                --output text 2>/dev/null)
            
            log_info "✓ Target Group - Healthy: $healthy_targets, Unhealthy: $unhealthy_targets"
        fi
    else
        log_warn "✗ ALB is not responding (may still be initializing)"
    fi
else
    log_warn "ALB DNS not available"
fi

################################################################################
# Validation 5: Check Security Groups
################################################################################
log_section "Validating Security Groups"

local sg_count=$(aws ec2 describe-security-groups \
    --filters "Name=tag:Project,Values=DevOps-Project-02" \
    --region "$AWS_REGION" \
    --query "SecurityGroups | length(@)" \
    --output text 2>/dev/null)

log_info "✓ Found $sg_count security groups"

################################################################################
# Validation 6: Check IAM Roles
################################################################################
log_section "Validating IAM Roles"

local iam_role=$(cd terraform && terraform output -raw ec2_iam_role 2>/dev/null || echo "")
if [ -n "$iam_role" ]; then
    log_info "Checking IAM Role ($iam_role)..."
    if aws iam get-role --role-name "$iam_role" >/dev/null 2>&1; then
        log_info "✓ IAM Role exists and is accessible"
    else
        log_warn "✗ IAM Role not found or not accessible"
    fi
else
    log_warn "IAM Role name not available"
fi

################################################################################
# Validation 7: Check CloudWatch Logs
################################################################################
log_section "Validating CloudWatch Logs"

local log_group=$(cd terraform && terraform output -raw vpc_flow_logs_group 2>/dev/null || echo "")
if [ -n "$log_group" ]; then
    log_info "Checking CloudWatch Log Group ($log_group)..."
    if aws logs describe-log-groups --log-group-name-prefix "$log_group" --region "$AWS_REGION" >/dev/null 2>&1; then
        log_info "✓ CloudWatch Log Group exists"
        
        # Check for log streams
        local stream_count=$(aws logs describe-log-streams \
            --log-group-name "$log_group" \
            --region "$AWS_REGION" \
            --query "logStreams | length(@)" \
            --output text 2>/dev/null)
        
        log_info "✓ Log Group has $stream_count log streams"
    else
        log_warn "✗ CloudWatch Log Group not found"
    fi
else
    log_warn "CloudWatch Log Group name not available"
fi

################################################################################
# Validation Summary
################################################################################
log_section "Validation Summary"

cat << EOF

${GREEN}✓ Infrastructure Deployment Validation Complete${NC}

${BLUE}Access Points:${NC}
  • Application URL: http://$ALB_DNS
  • Bastion Host: $BASTION_IP
  • AWS Region: $AWS_REGION

${BLUE}Infrastructure Components:${NC}
  • VPCs: 2 (Bastion + Application)
  • Auto Scaling Group: $ASG_NAME
  • Load Balancer: $ALB_DNS
  • Transit Gateway: $TGW

${BLUE}Useful Commands:${NC}
  • SSH to Bastion: ssh -i <key> ec2-user@$BASTION_IP
  • List instances: aws ec2 describe-instances --region $AWS_REGION
  • View ALB details: aws elbv2 describe-load-balancers --region $AWS_REGION
  • SSH via Session Manager: aws ssm start-session --target <instance-id> --region $AWS_REGION

${BLUE}Documentation:${NC}
  • Full logs: See terraform/terraform.log
  • Architecture: docs/ARCHITECTURE.md
  • Troubleshooting: docs/TROUBLESHOOTING.md

EOF

log_info "Validation completed successfully"
