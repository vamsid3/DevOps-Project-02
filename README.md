# Deploy Scalable VPC Architecture on AWS Cloud

A comprehensive DevOps project demonstrating the deployment of a highly available, scalable VPC architecture on AWS using Infrastructure as Code (Terraform), automation scripts, and best practices.

## 📋 Project Overview

This project deploys a production-ready VPC architecture with:
- **Two isolated VPCs** for different purposes
- **Transit Gateway** for inter-VPC communication
- **Auto Scaling Group** for application servers across multiple AZs
- **Application Load Balancer** for traffic distribution
- **Bastion Host** for secure access to private instances
- **VPC Flow Logs** for monitoring and troubleshooting
- **CloudWatch Integration** for monitoring and custom metrics
- **Golden AMI** with pre-configured dependencies

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────┐
│                    Internet                         │
└──────────────┬──────────────────────────────────────┘
               │
        ┌──────▼──────┐
        │ Internet GW  │
        └──────┬──────┘
               │
    ┌──────────┴──────────┐
    │                     │
    │   ALB (Public)      │
    │   Port 80/443       │
    │                     │
    └──────────┬──────────┘
               │
        ┌──────▼──────────────────────────┐
        │  Auto Scaling Group             │
        │  Private Subnets (Multi-AZ)     │
        │  Application Servers            │
        └─────────────────────────────────┘
               │
        ┌──────▼──────┐
        │ NAT Gateway │
        └──────┬──────┘
               │
        ┌──────▼──────────────┐
        │  Internet (Outbound)│
        └─────────────────────┘
```

## 📂 Project Structure

```
DevOps-Project-02/
├── README.md                          # Project documentation
├── terraform/                         # Terraform IaC
│   ├── main.tf                       # Main Terraform configuration
│   ├── vpc.tf                        # VPC and networking
│   ├── security_groups.tf            # Security group definitions
│   ├── asg.tf                        # Auto Scaling Group
│   ├── alb.tf                        # Application Load Balancer
│   ├── variables.tf                  # Variable definitions
│   ├── outputs.tf                    # Output definitions
│   ├── terraform.tfvars              # Terraform variables
│   └── backend.tf                    # Remote state configuration
├── scripts/
│   ├── golden-ami-setup.sh          # Golden AMI creation script
│   ├── deploy.sh                    # Main deployment script
│   ├── destroy.sh                   # Infrastructure cleanup script
│   ├── validate.sh                  # Deployment validation script
│   └── utils.sh                     # Utility functions
├── iam-policies/
│   ├── ec2-ssm-s3-policy.json       # EC2 IAM role policy
│   └── bastion-policy.json          # Bastion host IAM policy
├── html-web-app/
│   ├── index.html                   # Main web application
│   └── assets/
│       └── style.css                # Styling
└── docs/
    ├── ARCHITECTURE.md              # Architecture documentation
    ├── DEPLOYMENT_GUIDE.md          # Step-by-step deployment guide
    ├── TROUBLESHOOTING.md           # Troubleshooting guide
    └── PREREQUISITES.md             # Prerequisites and setup
```

## ✅ Prerequisites

- AWS Account with appropriate permissions
- AWS CLI v2 configured with credentials
- Terraform >= 1.0
- Bash shell (for scripts)
- Git
- Domain name (optional, for Route53)

## 🚀 Quick Start

### 1. Clone the Repository
```bash
git clone https://github.com/<your-username>/DevOps-Project-02.git
cd DevOps-Project-02
```

### 2. Prepare Golden AMI
```bash
bash scripts/golden-ami-setup.sh
```

### 3. Configure Terraform
```bash
cd terraform
# Edit terraform.tfvars with your values
vim terraform.tfvars
```

### 4. Deploy Infrastructure
```bash
bash ../scripts/deploy.sh
```

### 5. Validate Deployment
```bash
bash ../scripts/validate.sh
```

## 📝 Deployment Steps

1. **Create Golden AMI**: Build a custom AMI with Apache, CloudWatch Agent, and AWS SSM Agent
2. **Deploy VPC Infrastructure**: Use Terraform to create two VPCs with Transit Gateway
3. **Configure Auto Scaling**: Deploy application servers across multiple AZs
4. **Setup Load Balancer**: Configure ALB for traffic distribution
5. **Validate Deployment**: Verify all components are working correctly

## 🔒 Security Features

- Security groups with least-privilege access
- Bastion host for SSH access to private instances
- AWS Session Manager for secure shell access
- VPC Flow Logs for network monitoring
- IAM roles with specific permissions
- Private subnets for application servers

## 📊 Monitoring & Logging

- CloudWatch Logs for VPC Flow Logs
- Custom CloudWatch metrics from EC2 instances
- CloudWatch Agent for comprehensive monitoring
- Application Load Balancer access logs

## 🛠️ Configuration

All configuration is managed through:
- `terraform/terraform.tfvars` - Infrastructure variables
- `scripts/` - Automation and deployment scripts
- `iam-policies/` - IAM role definitions

## 🧹 Cleanup

To destroy the infrastructure:
```bash
bash scripts/destroy.sh
```

## 📚 Documentation

- [Architecture Documentation](docs/ARCHITECTURE.md)
- [Deployment Guide](docs/DEPLOYMENT_GUIDE.md)
- [Troubleshooting Guide](docs/TROUBLESHOOTING.md)
- [Prerequisites](docs/PREREQUISITES.md)

## 🐛 Troubleshooting

Common issues and solutions are documented in [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)

## 👨‍💻 Author

Created as a comprehensive DevOps demonstration project showcasing AWS best practices, Infrastructure as Code, and automation.

## 📄 License

This project is provided as-is for educational purposes.

## 🙋 Support

For issues, questions, or suggestions, please refer to the documentation or reach out via GitHub Issues.

---

**Last Updated**: April 2026
