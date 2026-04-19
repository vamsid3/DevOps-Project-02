# Architecture Documentation

## Overview

DevOps-Project-02 deploys a highly available, scalable VPC architecture on AWS using Infrastructure as Code (Terraform). The architecture follows AWS best practices for security, scalability, and monitoring.

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                           Internet                                  │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                    ┌──────▼──────┐
                    │ Internet GW  │
                    └──────┬──────┘
                           │
        ┌──────────────────┼──────────────────┐
        │                  │                  │
        │         ┌────────▼────────┐         │
        │         │   ALB (Public)  │         │
        │         │  Port 80/443    │         │
        │         └────────┬────────┘         │
        │                  │                  │
        │    ┌─────────────┴──────────────┐   │
        │    │                            │   │
    ┌───▼────▼────┐          ┌───────────▼────▼───┐
    │  Bastion    │          │  Application VPC   │
    │  VPC        │          │  172.32.0.0/16     │
    │192.168.0.0  │          │                    │
    │  /16        │          │  ┌────────────┐    │
    │             │          │  │ ASG (Priv) │    │
    │ ┌─────────┐ │          │  │ Min:2      │    │
    │ │ Bastion │ │          │  │ Max:4      │    │
    │ │ Host    │ │          │  │ Multi-AZ   │    │
    │ │ EIP     │ │          │  └────────────┘    │
    │ └─────────┘ │          │                    │
    │             │          └────────────────────┘
    └───┬──────┬──┘                    │
        │      └────────┐             │
        │               │             │
    ┌───▼───┐        ┌──▼────┐   ┌────▼─┐
    │ IGW   │        │ TGW   │   │IGW   │
    └───────┘        └───────┘   └──────┘
        │                │           │
        └────────────────┼───────────┘
                         │
                   ┌─────▼─────┐
                   │   NAT GW   │
                   └────────────┘
                         │
                    Internet (Out)
```

## VPC Design

### Bastion VPC (192.168.0.0/16)

**Purpose**: Provides secure access point to application servers

**Subnets**:
- Public Subnet 1: 192.168.1.0/24 (AZ-1)
- Public Subnet 2: 192.168.2.0/24 (AZ-2)

**Components**:
- Bastion Host EC2 instance with Elastic IP
- Internet Gateway for inbound/outbound traffic
- NAT Gateway for application server outbound traffic
- Security group allowing SSH from public internet

### Application VPC (172.32.0.0/16)

**Purpose**: Hosts scalable application servers in private subnets

**Subnets**:
- Private Subnet 1: 172.32.1.0/24 (AZ-1)
- Private Subnet 2: 172.32.2.0/24 (AZ-2)
- Public Subnet 1: 172.32.10.0/24 (AZ-1) - For ALB
- Public Subnet 2: 172.32.11.0/24 (AZ-2) - For ALB

**Components**:
- Application Load Balancer in public subnets
- Auto Scaling Group with EC2 instances in private subnets
- NAT Gateway for outbound internet access
- Internet Gateway for ALB public access
- Transit Gateway attachment for bastion VPC communication

## Security Architecture

### Security Groups

```
┌─────────────────────────────────────────────┐
│          Bastion SG (192.168.0.0/16)        │
├─────────────────────────────────────────────┤
│ Ingress:                                    │
│   • SSH (Port 22) from 0.0.0.0/0 (public) │
│ Egress:                                     │
│   • All traffic to 0.0.0.0/0                │
└─────────────────────────────────────────────┘
         │
         └──► Transit Gateway ──► ┌──────────────────────────────┐
                                  │   Application SG (App VPC)   │
                                  ├──────────────────────────────┤
                                  │ Ingress:                     │
                                  │   • SSH (22) from Bastion SG │
                                  │   • HTTP (80) from ALB SG    │
                                  │   • HTTPS (443) from ALB SG  │
                                  │ Egress:                      │
                                  │   • All traffic to 0.0.0.0/0 │
                                  └──────────────────────────────┘

┌─────────────────────────────────────────────┐
│      ALB SG (Application VPC - Public)      │
├─────────────────────────────────────────────┤
│ Ingress:                                    │
│   • HTTP (Port 80) from 0.0.0.0/0          │
│   • HTTPS (Port 443) from 0.0.0.0/0        │
│ Egress:                                     │
│   • All traffic to 0.0.0.0/0                │
└─────────────────────────────────────────────┘
         │
         └──► Application Servers (Private SG)
```

### Network Access Flow

1. **Internet to ALB**: Direct through Internet Gateway
2. **ALB to App Servers**: Through security group rules
3. **Admin to Bastion**: SSH from internet (0.0.0.0/0)
4. **Bastion to App Servers**: Through Transit Gateway and security group rules
5. **App Servers to Internet**: Through NAT Gateway

### IAM Roles and Policies

**EC2 Role (for app servers)**:
- `AmazonSSMManagedInstanceCore`: AWS Systems Manager access
- `CloudWatchAgentServerPolicy`: CloudWatch metrics
- Custom S3 policy: Read-only access to app configuration bucket

**Transit Gateway**: Allows VPC-to-VPC communication without public internet

## High Availability & Scalability

### Auto Scaling Configuration

**Launch Template Features**:
- Golden AMI with pre-configured dependencies
- Instance type: t3.micro
- Security group with restricted access
- IAM role with necessary permissions
- User data script to pull and deploy application

**Auto Scaling Group**:
- Minimum: 2 instances
- Maximum: 4 instances
- Desired: 2 instances
- Spans 2 Availability Zones
- Health check type: ELB

### Scaling Policies

**Scale Up**:
- Triggered when CPU utilization ≥ 70%
- Cooldown period: 5 minutes
- Adds 1 instance

**Scale Down**:
- Triggered when CPU utilization ≤ 30%
- Cooldown period: 5 minutes
- Removes 1 instance

## Load Balancing

### Application Load Balancer

**Configuration**:
- Type: Layer 7 (Application)
- Subnets: Public subnets across 2 AZs
- Target type: EC2 instances
- Protocol: HTTP (Port 80)

**Health Checks**:
- Protocol: HTTP
- Path: /
- Port: 80
- Matcher: 200
- Interval: 30 seconds
- Timeout: 3 seconds
- Healthy threshold: 2
- Unhealthy threshold: 2

## Monitoring & Logging

### CloudWatch Integration

**VPC Flow Logs**:
- Captured for both VPCs
- Sent to CloudWatch Log Group
- Provides network traffic visibility
- Useful for troubleshooting and security analysis

**CloudWatch Metrics**:
- ALB metrics (request count, latency, target health)
- ASG metrics (instance count, scaling activities)
- EC2 metrics (CPU, network, disk)
- Custom metrics from CloudWatch Agent

**CloudWatch Alarms**:
- High CPU utilization (≥70%) → Scale up
- Low CPU utilization (≤30%) → Scale down
- Unhealthy targets in target group

**CloudWatch Logs**:
- VPC Flow Logs
- Application logs
- System logs from CloudWatch Agent

## Data Flow Diagram

```
Request Flow:
1. User Request → ALB DNS Name
2. ALB resolves via Route53
3. ALB routes to Target Group
4. Target Group forwards to healthy ASG instance
5. Instance processes request
6. Response returned to ALB
7. ALB sends response to user

Scale-up Flow:
1. CloudWatch detects high CPU (≥70%)
2. Triggers scale-up alarm
3. Auto Scaling Group launches new instance
4. Instance runs user data script
5. Instance registers with Target Group
6. Load Balancer performs health checks
7. Instance added to active targets

Bastion Access Flow:
1. Admin → Bastion Host (SSH + EIP)
2. Bastion → Private App Server (via Transit Gateway)
3. Transit Gateway routes through private subnet
4. Security group allows SSH from Bastion SG
```

## Disaster Recovery

### Backup Strategy

**Golden AMI**:
- Contains pre-configured environment
- Enables quick recovery and scaling
- Versioned and maintained

**S3 Configuration Bucket**:
- Versioning enabled
- Encryption enabled
- Contains application configurations
- Accessible only by EC2 role

### Recovery Procedures

**Instance Failure**:
1. ASG detects instance failure
2. Launches replacement instance
3. User data script configures instance
4. Instance joins target group

**AZ Failure**:
1. Instances in failed AZ terminate
2. ASG launches replacement instances in healthy AZ
3. Load balancer updates target group
4. Traffic continues to healthy instances

**Complete Failure**:
1. Terraform state contains full configuration
2. Run `terraform apply` to recreate infrastructure
3. Golden AMI available for quick instance launch
4. S3 bucket restores configurations

## Cost Optimization

### Resource Selection

**Instance Type**: t3.micro
- Cost-effective for demo/light workloads
- Burstable performance
- Eligible for free tier (for new accounts)

**Minimum Instances**: 2
- Provides high availability
- Balances cost and redundancy

**Maximum Instances**: 4
- Prevents runaway costs
- Sufficient for scaling scenarios

### Cost Monitoring

- CloudWatch billing alerts
- AWS Cost Explorer integration
- Resource tagging for cost allocation
- NAT Gateway charges monitoring

## Compliance & Security Best Practices

✓ **VPC Isolation**: Separate VPCs for security zones
✓ **Least Privilege**: Security groups allow only required traffic
✓ **Encryption**: S3 bucket encryption enabled
✓ **Logging**: VPC Flow Logs and CloudWatch Logs enabled
✓ **IAM Roles**: EC2 uses roles instead of access keys
✓ **Multi-AZ**: High availability across zones
✓ **Infrastructure as Code**: Version-controlled infrastructure
✓ **Bastion Host**: Controlled SSH access point
✓ **Session Manager**: Keyless SSH access option
✓ **Monitoring**: Comprehensive monitoring and alerting

## Scalability Considerations

- **Horizontal Scaling**: ASG adds/removes instances based on demand
- **Load Distribution**: ALB distributes traffic across instances
- **Multi-AZ**: Spans availability zones for fault tolerance
- **Auto-healing**: Automatically replaces failed instances
- **Custom Metrics**: Can extend monitoring with application metrics

---

**Last Updated**: April 2026
