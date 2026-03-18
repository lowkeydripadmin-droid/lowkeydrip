#!/bin/bash
# ============================================
# LOWKEY DRIP — EC2 Server Setup Script
# Run ONCE on a fresh Ubuntu 22.04 EC2 instance
# Usage: chmod +x scripts/ec2-setup.sh && ./scripts/ec2-setup.sh
# ============================================

set -e  # exit on any error

echo "============================================"
echo "🚀 LOWKEY DRIP — EC2 Setup Starting"
echo "============================================"

# ── 1. System Update ──────────────────────
echo "📦 Updating system packages..."
sudo apt-get update -y
sudo apt-get upgrade -y

# ── 2. Install Docker ─────────────────────
echo "🐳 Installing Docker..."
sudo apt-get install -y \
    ca-certificates \
    curl \
    gnupg \
    lsb-release

sudo mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
    sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
    sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update -y
sudo apt-get install -y docker-ce docker-ce-cli containerd.io

# Add ubuntu user to docker group (no sudo needed)
sudo usermod -aG docker ubuntu

# ── 3. Install Docker Compose ─────────────
echo "🔧 Installing Docker Compose..."
sudo apt-get install -y docker-compose-plugin

# ── 4. Install AWS CLI ────────────────────
echo "☁️  Installing AWS CLI..."
sudo apt-get install -y unzip
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install
rm -rf awscliv2.zip aws/

# ── 5. Configure AWS credentials ──────────
echo ""
echo "⚠️  Enter your AWS credentials (for ECR access):"
aws configure

# ── 6. Create app directory ───────────────
echo "📁 Creating app directory..."
mkdir -p /home/ubuntu/lowkeydrip
cd /home/ubuntu/lowkeydrip

# ── 7. Create .env file ───────────────────
echo ""
echo "⚠️  Creating .env file — fill in your production values:"
cat > .env << 'EOF'
NODE_ENV=production
APP_PORT=80

# AWS RDS Connection (fill these in)
POSTGRES_HOST=YOUR_RDS_ENDPOINT.rds.amazonaws.com
POSTGRES_PORT=5432
POSTGRES_DB=lowkeydrip
POSTGRES_USER=lowkeydrip_user
POSTGRES_PASSWORD=YOUR_STRONG_PASSWORD

# Razorpay (fill when ready)
# RAZORPAY_KEY_ID=rzp_live_xxxx
# RAZORPAY_KEY_SECRET=xxxx
EOF

echo "📝 Edit /home/ubuntu/lowkeydrip/.env with your actual values!"

# ── 8. Install Certbot for HTTPS ──────────
echo "🔒 Installing Certbot (SSL)..."
sudo apt-get install -y certbot
echo "   Run after DNS is pointed: sudo certbot certonly --standalone -d yourdomain.com"

# ── 9. Setup log rotation ─────────────────
echo "📋 Setting up log rotation..."
sudo tee /etc/logrotate.d/docker-containers << 'EOF'
/var/lib/docker/containers/*/*.log {
    rotate 7
    daily
    compress
    missingok
    delaycompress
    copytruncate
}
EOF

# ── 10. Enable Docker on startup ──────────
sudo systemctl enable docker
sudo systemctl start docker

echo ""
echo "============================================"
echo "✅ EC2 Setup Complete!"
echo "============================================"
echo ""
echo "📋 NEXT STEPS:"
echo "1. Edit /home/ubuntu/lowkeydrip/.env with real values"
echo "2. Add GitHub Secrets (see README)"
echo "3. Push to main branch → auto deploy!"
echo ""
echo "🔑 GitHub Secrets needed:"
echo "   AWS_ACCESS_KEY_ID"
echo "   AWS_SECRET_ACCESS_KEY"
echo "   EC2_HOST=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)"
echo "   EC2_USER=ubuntu"
echo "   EC2_SSH_KEY=(your .pem file contents)"
echo ""
