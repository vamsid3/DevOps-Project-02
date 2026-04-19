# Troubleshooting Guide

## Common Issues and Solutions

### 1. Terraform Issues

#### Issue: "Error: error reading ec2_key_pair: The key pair does not exist"

**Cause**: SSH key pair referenced in Terraform doesn't exist in AWS

**Solution**:
```bash
# Create the key pair first
aws ec2 create-key-pair --key-name devops-project-02-key --query 'KeyMaterial' --output text > ~/.ssh/devops-project-02-key.pem

chmod 400 ~/.ssh/devops-project-02-key.pem

# Then run terraform apply
```

#### Issue: "Error: error creating instance: UnauthorizedOperation"

**Cause**: IAM user doesn't have EC2 permissions

**Solution**:
- Ask AWS account administrator to add EC2 permissions to your IAM user
- Ensure policy includes: ec2:RunInstances, ec2:AuthorizeSecurityGroupIngress, etc.

#### Issue: "Error: InvalidAMIID.NotFound: The image id 'ami-xxxxx' does not exist"

**Cause**: AMI not found in selected region

**Solution**:
```bash
# List available AMIs
aws ec2 describe-images --owners self --query 'Images[*].[ImageId,Name]' --region us-east-1

# Ensure Golden AMI was created successfully
# Create it again if needed
bash scripts/golden-ami-setup.sh --instance-id i-xxxxxxxxx
```

### 2. EC2 Instance Issues

#### Issue: Instances not reaching "running" state

**Cause**: Various reasons (insufficient capacity, account limits, etc.)

**Solution**:
```bash
# Check instance status
aws ec2 describe-instances --instance-ids i-xxxxxxxxx --query 'Reservations[0].Instances[0].StateTransitionReason'

# Check account limits
aws ec2 describe-account-attributes

# Try different instance type or availability zone
# Update terraform.tfvars and reapply
```

#### Issue: Cannot SSH to bastion host

**Cause**: Security group or network configuration issues

**Solution**:
```bash
# Verify security group allows SSH from your IP
aws ec2 describe-security-groups --group-names devops-project-02-bastion-sg

# Check if security group has port 22 open
# Update allowed_ssh_cidr in terraform.tfvars if needed

# Verify Bastion Host has EIP
aws ec2 describe-addresses --filter "Name=instance-id,Values=i-xxxxxxxxx"

# Try SSH with verbose output
ssh -vvv -i ~/.ssh/devops-project-02-key ec2-user@<bastion-public-ip>
```

#### Issue: Application servers not accessible

**Cause**: Security group, routing, or load balancer configuration issues

**Solution**:
```bash
# Check application server security group
aws ec2 describe-security-groups --group-ids sg-xxxxxxxxx

# Verify route tables
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=vpc-xxxxxxxxx"

# Check load balancer target health
aws elbv2 describe-target-health --target-group-arn arn:aws:elasticloadbalancing:...

# SSH to instance and check httpd service
sudo systemctl status httpd
sudo tail -f /var/log/httpd/error_log
```

### 3. Load Balancer Issues

#### Issue: "Connection refused" when accessing ALB URL

**Cause**: 
- Targets not healthy
- Application not running
- Security group blocking traffic

**Solution**:
```bash
# Check target health
aws elbv2 describe-target-health --target-group-arn <arn>

# Check if targets are registered
aws elbv2 describe-target-groups

# SSH to instance and verify Apache
sudo systemctl status httpd
sudo systemctl start httpd  # if stopped

# Check security groups
aws ec2 describe-security-groups --group-ids <sg-id>

# Check application logs
sudo tail -f /var/log/httpd/access_log
sudo tail -f /var/log/httpd/error_log
```

#### Issue: "502 Bad Gateway" error

**Cause**: 
- All targets are unhealthy
- Instance health check failing

**Solution**:
```bash
# Check target health
aws elbv2 describe-target-health --target-group-arn <arn>

# SSH to instance and check service
sudo systemctl status httpd
sudo curl http://localhost/

# Check security group rules between ALB and targets
aws ec2 describe-security-groups

# Review CloudWatch metrics
aws cloudwatch get-metric-statistics --namespace AWS/ApplicationELB
```

### 4. Auto Scaling Issues

#### Issue: Auto Scaling Group not scaling instances

**Cause**: 
- Alarms not triggering
- Scaling policies not configured
- Insufficient capacity

**Solution**:
```bash
# Check ASG configuration
aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names devops-project-02-asg

# Check scaling policies
aws autoscaling describe-policies --auto-scaling-group-name devops-project-02-asg

# Check CloudWatch alarms
aws cloudwatch describe-alarms --alarm-name-prefix devops-project-02

# Check scaling activities
aws autoscaling describe-scaling-activities --auto-scaling-group-name devops-project-02-asg

# Manually trigger scaling for testing
aws autoscaling set-desired-capacity --auto-scaling-group-name devops-project-02-asg --desired-capacity 3
```

#### Issue: Instances rapidly terminating and restarting

**Cause**: 
- Health check failing
- Instance resource exhaustion
- Application crashed

**Solution**:
```bash
# Check instance system status
aws ec2 describe-instance-status --instance-ids i-xxxxxxxxx

# SSH and check disk space
df -h

# Check memory usage
free -h

# Check cloud-init logs
sudo cat /var/log/cloud-init-output.log

# Check system logs
sudo dmesg | tail -50

# Check application
sudo tail -f /var/log/httpd/error_log
```

### 5. Network and Connectivity Issues

#### Issue: Cannot reach application servers from Bastion

**Cause**: Transit Gateway not properly configured or security groups blocking

**Solution**:
```bash
# Verify Transit Gateway attachments
aws ec2 describe-transit-gateway-attachments

# Check route tables for Transit Gateway routes
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=vpc-xxxxxxxxx"

# Verify security groups allow traffic
aws ec2 describe-security-groups --group-ids sg-app

# Test from Bastion using Session Manager
aws ssm start-session --target <bastion-instance-id>
# Then: ping <private-ip>
# Or: ssh ec2-user@<private-ip>
```

#### Issue: No internet connectivity from application servers

**Cause**: 
- NAT Gateway not functioning
- Route tables not configured correctly

**Solution**:
```bash
# Check NAT Gateway status
aws ec2 describe-nat-gateways

# Check route tables for NAT Gateway route
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=vpc-app"

# SSH and test connectivity
ssh ec2-user@<private-ip> (via bastion)
curl https://www.google.com

# Check security group outbound rules
aws ec2 describe-security-groups --group-ids sg-app
```

### 6. CloudWatch and Monitoring Issues

#### Issue: No logs appearing in CloudWatch Log Group

**Cause**: 
- VPC Flow Logs not enabled
- IAM role missing permissions
- CloudWatch Agent not running

**Solution**:
```bash
# Check if VPC Flow Logs are enabled
aws ec2 describe-flow-logs

# Check CloudWatch Log Group
aws logs describe-log-groups --log-group-name-prefix "/aws/vpc/flowlogs"

# Check CloudWatch Agent on instance
sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a query \
  -m ec2

# Check IAM role permissions
aws iam get-role-policy --role-name devops-project-02-ec2-role --policy-name ...
```

#### Issue: Alarms not triggering

**Cause**: 
- Metrics not being collected
- Alarm thresholds not reached
- Alarm actions not configured

**Solution**:
```bash
# Verify metrics are being published
aws cloudwatch list-metrics --namespace AWS/EC2 --dimensions Name=AutoScalingGroupName,Value=devops-project-02-asg

# Check alarm configuration
aws cloudwatch describe-alarms --alarm-name-prefix devops-project-02

# Verify alarm actions (SNS topics, ASG policies)
aws autoscaling describe-policies --policy-names devops-project-02-scale-up

# Test scaling manually
aws autoscaling set-desired-capacity --auto-scaling-group-name devops-project-02-asg --desired-capacity 3
```

### 7. IAM and Permissions Issues

#### Issue: "AccessDenied" errors from EC2 instances

**Cause**: IAM role missing permissions

**Solution**:
```bash
# Check IAM role attached to instances
aws iam get-role --role-name devops-project-02-ec2-role

# Check inline policies
aws iam list-role-policies --role-name devops-project-02-ec2-role

# Check attached policies
aws iam list-attached-role-policies --role-name devops-project-02-ec2-role

# Add missing policy if needed
# Edit terraform/asg.tf and update IAM policy
```

### 8. S3 Bucket Issues

#### Issue: "Access Denied" when accessing S3 bucket from EC2

**Cause**: 
- S3 bucket policy not allowing access
- IAM role policy missing permissions
- Bucket name mismatch

**Solution**:
```bash
# Verify bucket exists
aws s3 ls

# Check bucket policy
aws s3api get-bucket-policy --bucket devops-project-02-app-config-xxxxx

# Check IAM role S3 permissions
aws iam get-role-policy --role-name devops-project-02-ec2-role --policy-name devops-project-02-s3-policy

# Verify from EC2 instance
aws s3 ls s3://devops-project-02-app-config-xxxxx
```

### 9. User Data and Initialization Issues

#### Issue: Instances not running application after launch

**Cause**: 
- User data script failed
- Git clone failed
- Apache not starting

**Solution**:
```bash
# SSH to instance
ssh ec2-user@<instance-ip>

# Check user data execution
sudo cat /var/log/cloud-init-output.log

# Check Apache
sudo systemctl status httpd
sudo tail -f /var/log/httpd/error_log

# Check /var/www/html
ls -la /var/www/html/

# Check git clone
git clone <repo-url> /tmp/test

# Manually run user data commands for testing
```

### 10. Cost and Resource Issues

#### Issue: Unexpected AWS charges

**Cause**: 
- NAT Gateway usage
- Redundant resources
- Long-running instances

**Solution**:
```bash
# Review AWS Cost Explorer
# Check for:
# - NAT Gateway costs
# - Elastic IP charges
# - EC2 instance runtime

# Destroy unused resources
bash scripts/destroy.sh

# Check for undeleted resources
aws ec2 describe-instances --filters "Name=instance-state-name,Values=stopped,running"
aws ec2 describe-nat-gateways
aws s3 ls
```

## Useful Debugging Commands

```bash
# Get comprehensive infrastructure status
aws ec2 describe-instances --filters "Name=tag:Project,Values=DevOps-Project-02" --query 'Reservations[*].Instances[*].[InstanceId,InstanceType,State.Name,PrivateIpAddress,PublicIpAddress]'

# Monitor ASG in real-time
watch -n 5 'aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names devops-project-02-asg --query "AutoScalingGroups[0].Instances[*].[InstanceId,HealthStatus,LifecycleState]"'

# Monitor ALB targets
watch -n 5 'aws elbv2 describe-target-health --target-group-arn <arn> --query "TargetHealthDescriptions[*].[Target.Id,TargetHealth.State,TargetHealth.Reason]"'

# Stream CloudWatch logs
aws logs tail /aws/vpc/flowlogs/devops-project-02 --follow

# Get full error details from events
aws ec2 describe-instances --instance-ids i-xxxxxxxxx --query 'Reservations[0].Instances[0].[LaunchTime,StateTransitionReason,StatusChecks]'
```

## Getting Help

If issues persist:

1. **Check CloudTrail logs** for detailed API errors
   ```bash
   aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=<event-name>
   ```

2. **Review AWS Health Dashboard** for service issues

3. **Check Terraform logs** for configuration errors

4. **Consult AWS Documentation** for service-specific issues

5. **Create detailed issue report** with:
   - Error messages (full stack trace)
   - AWS region and account ID (masked)
   - Recent Terraform changes
   - Resource IDs affected
   - Timeline of when issue started

---

**Last Updated**: April 2026
