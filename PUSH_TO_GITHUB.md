# Push to GitHub Guide

This document provides step-by-step instructions for pushing your local DevOps-Project-02 to your GitHub account.

## Prerequisites

- GitHub account created at https://github.com
- GitHub CLI installed (optional) or use git commands
- SSH key for GitHub configured (recommended)
- Local project ready to push

## Option 1: Using Git Commands (Recommended)

### Step 1: Create GitHub Repository

1. Go to https://github.com/new
2. Repository name: `DevOps-Project-02`
3. Description: "Scalable VPC Architecture on AWS with Terraform, Automation Scripts, and Documentation"
4. Choose visibility:
   - **Public**: If you want to share with others
   - **Private**: If you want to keep it private
5. **Do NOT** initialize with README or .gitignore (we already have them)
6. Click "Create repository"
7. Copy the SSH URL (e.g., `git@github.com:your-username/DevOps-Project-02.git`)

### Step 2: Configure SSH Key (if not already done)

```bash
# Generate SSH key for GitHub
ssh-keygen -t ed25519 -C "your-email@example.com" -f ~/.ssh/github

# Add to SSH agent
eval "$(ssh-agent -s)"
ssh-add ~/.ssh/github

# Copy public key
cat ~/.ssh/github.pub
```

Add the public key to GitHub:
1. Go to GitHub Settings → SSH and GPG keys
2. Click "New SSH key"
3. Paste your public key
4. Give it a title and save

### Step 3: Add Remote and Push

```bash
# Navigate to project directory
cd C:\Users\ss\DevOps-Project-02

# Add remote repository
git remote add origin git@github.com:your-username/DevOps-Project-02.git

# Verify remote
git remote -v

# Push to GitHub
git branch -M main
git push -u origin main
```

**Output should show**:
```
Enumerating objects: 19, done.
Counting objects: 100% (19/19), done.
...
To github.com:your-username/DevOps-Project-02.git
 * [new branch]      main -> main
Branch 'main' set up to track remote branch 'main' from 'origin'.
```

## Option 2: Using HTTPS (Alternative)

If you prefer HTTPS instead of SSH:

```bash
# Navigate to project directory
cd C:\Users\ss\DevOps-Project-02

# Add remote with HTTPS
git remote add origin https://github.com/your-username/DevOps-Project-02.git

# Push to GitHub (will prompt for credentials)
git branch -M main
git push -u origin main

# GitHub will prompt for username and personal access token (not password)
```

**To create a Personal Access Token**:
1. Go to GitHub Settings → Developer settings → Personal access tokens
2. Generate new token with scopes: `repo`, `workflow`
3. Copy the token (it appears only once)
4. Use as password when prompted

## Option 3: Using GitHub CLI (if installed)

```bash
# Authenticate with GitHub
gh auth login

# Navigate to project
cd C:\Users\ss\DevOps-Project-02

# Create remote repository
gh repo create DevOps-Project-02 --public --source=. --remote=origin --push
```

## Verification

After pushing, verify everything is on GitHub:

```bash
# Check remote
git remote -v

# Check branch
git branch -a

# View commit history
git log --oneline
```

Or visit: `https://github.com/your-username/DevOps-Project-02`

## What Gets Pushed

**Included** (tracked by git):
```
✓ All Terraform files (*.tf)
✓ Bash scripts for automation
✓ IAM policies (JSON files)
✓ HTML web application
✓ Documentation (Markdown files)
✓ Configuration files
✓ .gitignore
✓ README.md
```

**Excluded** (by .gitignore):
```
✗ Terraform state files (*.tfstate)
✗ .terraform/ directory
✗ terraform.tfvars (secrets)
✗ SSH keys
✗ .DS_Store, *.swp
✗ IDE files (.vscode, .idea)
```

## Making Future Changes

After your initial push, making changes is simple:

```bash
# Make changes to files
# Edit Terraform files, scripts, documentation, etc.

# Check status
git status

# Stage changes
git add .

# Commit changes
git commit -m "Describe your changes here"

# Push to GitHub
git push origin main
```

## Branching Workflow (Optional)

For better organization:

```bash
# Create a new branch for features
git checkout -b feature/update-terraform

# Make changes and commit
git add .
git commit -m "Update Terraform configuration"

# Push branch to GitHub
git push -u origin feature/update-terraform

# Create Pull Request on GitHub, then merge to main
```

## Common Issues

### Issue: "Permission denied (publickey)"

**Solution**:
```bash
# Verify SSH key is added to agent
ssh-add ~/.ssh/github

# Test SSH connection
ssh -T git@github.com
# Should output: Hi your-username! You've successfully authenticated...
```

### Issue: "fatal: 'origin' does not appear to be a 'git' repository"

**Solution**:
```bash
# Check if you're in the project directory
pwd
cd C:\Users\ss\DevOps-Project-02

# Check git configuration
git remote -v

# Add remote if missing
git remote add origin git@github.com:your-username/DevOps-Project-02.git
```

### Issue: "fatal: refusing to merge unrelated histories"

**Solution** (if starting from existing GitHub repo):
```bash
git pull origin main --allow-unrelated-histories
git push -u origin main
```

## After Pushing to GitHub

1. **Update Documentation References**:
   - In files, update GitHub URLs from placeholder to actual
   - Example: Replace `https://github.com/your-username/your-app-repo.git` in terraform.tfvars

2. **Make Repository Discoverable**:
   - Add topics (DevOps, AWS, Terraform, IaC)
   - Add description
   - Star your own repository if public

3. **Share with Team**:
   - GitHub Settings → Manage access → Add collaborators
   - Send repository URL to team members
   - Set up branch protection rules

4. **Set Up CI/CD** (Optional):
   - GitHub Actions for Terraform validation
   - Automated testing and deployment

## Repository URL

After pushing, your repository will be available at:
```
https://github.com/your-username/DevOps-Project-02
```

Share this with team members who need access!

## Useful Git Commands

```bash
# Clone your repository
git clone git@github.com:your-username/DevOps-Project-02.git

# View commit history
git log --oneline --graph --all

# Undo last commit (keep changes)
git reset --soft HEAD~1

# Undo last commit (discard changes)
git reset --hard HEAD~1

# View differences
git diff

# View commit details
git show <commit-hash>

# Revert a commit
git revert <commit-hash>
```

## Protecting Main Branch (Recommended)

1. Go to repository Settings
2. Select "Branches"
3. Add branch protection rule for `main`
4. Require pull request reviews
5. Require status checks to pass
6. Restrict who can push to matching branches

This ensures code review before merging to main.

---

**Next Steps**:
1. Configure terraform.tfvars with your values
2. Create Golden AMI
3. Run deployment script: `bash scripts/deploy.sh`
4. Access your application
5. Commit any local changes: `git add . && git commit -m "message" && git push`

---

**Last Updated**: April 2026
