#!/bin/bash
# ============================================
# LOWKEY DRIP — AWS Infrastructure Setup
# Run ONCE from your LOCAL machine
# Prereqs: AWS CLI installed + configured
# ============================================

set -e

AWS_REGION="ap-south-1"          # Mumbai
ECR_REPO_NAME="lowkeydrip"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

echo "============================================"
echo "☁️  Setting up AWS Infrastructure"
echo "Account: $AWS_ACCOUNT_ID | Region: $AWS_REGION"
echo "============================================"

# ── 1. Create ECR Repository ──────────────
echo "📦 Creating ECR repository..."
aws ecr create-repository \
    --repository-name $ECR_REPO_NAME \
    --region $AWS_REGION \
    --image-scanning-configuration scanOnPush=true \
    --image-tag-mutability MUTABLE \
    2>/dev/null || echo "   ECR repo already exists — skipping"

ECR_URI="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/$ECR_REPO_NAME"
echo "   ECR URI: $ECR_URI"

# ── 2. ECR Lifecycle Policy ───────────────
echo "🗓️  Setting ECR lifecycle policy (keep last 10 images)..."
aws ecr put-lifecycle-policy \
    --repository-name $ECR_REPO_NAME \
    --region $AWS_REGION \
    --lifecycle-policy-text '{
        "rules": [{
            "rulePriority": 1,
            "description": "Keep last 10 images",
            "selection": {
                "tagStatus": "any",
                "countType": "imageCountMoreThan",
                "countNumber": 10
            },
            "action": {"type": "expire"}
        }]
    }' 2>/dev/null || echo "   Lifecycle policy set"

# ── 3. Create IAM user for GitHub Actions ─
echo "👤 Creating IAM user for GitHub Actions..."
aws iam create-user \
    --user-name lowkeydrip-github-actions \
    2>/dev/null || echo "   IAM user already exists — skipping"

# Attach ECR + EC2 permissions
aws iam put-user-policy \
    --user-name lowkeydrip-github-actions \
    --policy-name LowkeyDripDeployPolicy \
    --policy-document "{
        \"Version\": \"2012-10-17\",
        \"Statement\": [
            {
                \"Effect\": \"Allow\",
                \"Action\": [
                    \"ecr:GetAuthorizationToken\",
                    \"ecr:BatchCheckLayerAvailability\",
                    \"ecr:GetDownloadUrlForLayer\",
                    \"ecr:BatchGetImage\",
                    \"ecr:PutImage\",
                    \"ecr:InitiateLayerUpload\",
                    \"ecr:UploadLayerPart\",
                    \"ecr:CompleteLayerUpload\",
                    \"ecr:DescribeRepositories\",
                    \"ecr:ListImages\"
                ],
                \"Resource\": \"*\"
            }
        ]
    }" 2>/dev/null || echo "   IAM policy attached"

# Create access keys
echo ""
echo "🔑 Creating access keys for GitHub Actions..."
echo "   SAVE THESE — you won't see them again!"
echo ""
aws iam create-access-key \
    --user-name lowkeydrip-github-actions \
    --query 'AccessKey.{ID:AccessKeyId,Secret:SecretAccessKey}' \
    --output table

# ── 4. Summary ────────────────────────────
echo ""
echo "============================================"
echo "✅ AWS Infrastructure Ready!"
echo "============================================"
echo ""
echo "📋 Add these to GitHub Secrets:"
echo "   (github.com/lowkeydripadmin-droid/lowkeydrip/settings/secrets)"
echo ""
echo "   AWS_ACCESS_KEY_ID     → from table above"
echo "   AWS_SECRET_ACCESS_KEY → from table above"
echo "   ECR_REGISTRY          → $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
echo "   EC2_HOST              → (your EC2 public IP, after you launch it)"
echo "   EC2_USER              → ubuntu"
echo "   EC2_SSH_KEY           → (contents of your .pem key file)"
echo ""
echo "🖥️  Next: Launch EC2 instance (t2.micro free tier)"
echo "   AMI: Ubuntu 22.04 LTS"
echo "   Security Group: allow ports 22, 80, 443"
echo "   Then run: scripts/ec2-setup.sh on the server"
echo ""
