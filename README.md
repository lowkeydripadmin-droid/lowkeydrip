# LOWKEY DRIP 🪖 — Infrastructure & DevOps

> Full production setup: Docker + AWS EC2 + PostgreSQL + GitHub Actions CI/CD

---

## 🏗️ Architecture

```
Your Laptop
  └── docker compose up
        ├── nginx (port 80)
        └── postgres (port 5432)
              └── pgAdmin UI (port 5050)

Git Push to main
  └── GitHub Actions
        ├── Build Docker image
        ├── Push to AWS ECR
        └── SSH into EC2 → pull & restart container

AWS Production
  ├── EC2 (t2.micro) — runs Docker + Nginx
  ├── ECR — stores Docker images
  └── RDS (Postgres) — managed database
```

---

## 🚀 Quick Start (Local)

### Prerequisites
- [Docker Desktop](https://www.docker.com/products/docker-desktop/) installed
- Git

### Run locally
```bash
# 1. Clone the repo
git clone https://github.com/lowkeydripadmin-droid/lowkeydrip.git
cd lowkeydrip

# 2. Set up environment
cp .env.example .env
# Edit .env if needed (defaults work for local)

# 3. Start everything
docker compose up

# ✅ Site live at: http://localhost
# ✅ DB running at: localhost:5432
```

### Useful commands
```bash
npm run dev              # start (same as docker compose up)
npm run dev:build        # rebuild and start
npm run down             # stop all containers
npm run down:volumes     # stop + delete DB data (fresh start)
npm run logs             # tail logs
npm run db:shell         # open postgres shell
npm run dev:tools        # start with pgAdmin UI at http://localhost:5050
```

---

## ☁️ AWS Setup (One Time)

### Step 1 — AWS Account & CLI
1. Create AWS account at [aws.amazon.com](https://aws.amazon.com)
2. Install AWS CLI: https://aws.amazon.com/cli/
3. Run `aws configure` with your root/IAM credentials

### Step 2 — Run the AWS setup script
```bash
chmod +x scripts/aws-setup.sh
./scripts/aws-setup.sh
```
This creates:
- ECR repository to store Docker images
- IAM user `lowkeydrip-github-actions` with deploy permissions
- Access keys for GitHub Actions

### Step 3 — Launch EC2 Instance
1. Go to AWS Console → EC2 → Launch Instance
2. Settings:
   - **AMI**: Ubuntu Server 22.04 LTS
   - **Instance type**: t2.micro (free tier) or t3.small
   - **Storage**: 20GB gp3
   - **Security Group**: open ports `22` (SSH), `80` (HTTP), `443` (HTTPS)
3. Create or select a `.pem` key pair — **save it**
4. Launch → note the **Public IP**

### Step 4 — Setup the EC2 server
```bash
# SSH into your EC2
ssh -i your-key.pem ubuntu@YOUR_EC2_IP

# Download and run setup script
curl -sSL https://raw.githubusercontent.com/lowkeydripadmin-droid/lowkeydrip/main/scripts/ec2-setup.sh | bash
```

### Step 5 — AWS RDS (Production Database)
1. AWS Console → RDS → Create Database
2. Settings:
   - **Engine**: PostgreSQL 16
   - **Template**: Free tier (or Production)
   - **DB name**: `lowkeydrip`
   - **Username**: `lowkeydrip_user`
   - **Password**: something strong
   - **VPC**: same as your EC2
3. Note the **Endpoint URL**
4. Update `/home/ubuntu/lowkeydrip/.env` on EC2 with the RDS endpoint

---

## 🔐 GitHub Secrets Setup

Go to: `github.com/lowkeydripadmin-droid/lowkeydrip/settings/secrets/actions`

Add these secrets:

| Secret | Value |
|--------|-------|
| `AWS_ACCESS_KEY_ID` | From `aws-setup.sh` output |
| `AWS_SECRET_ACCESS_KEY` | From `aws-setup.sh` output |
| `EC2_HOST` | Your EC2 public IP |
| `EC2_USER` | `ubuntu` |
| `EC2_SSH_KEY` | Contents of your `.pem` file (`cat your-key.pem`) |

---

## 🔄 CI/CD Pipeline

Every `git push` to `main` triggers:

```
Push to main
  │
  ├─► [Build Job]
  │     ├── Checkout code
  │     ├── Login to ECR
  │     └── Build + push Docker image
  │
  └─► [Deploy Job] (only on main, not PRs)
        ├── SSH into EC2
        ├── Pull new Docker image
        ├── Stop old container
        ├── Start new container
        ├── Health check /health endpoint
        └── ✅ Live in ~2 minutes
```

### Making changes
```bash
# Edit any file locally
# Test locally first:
docker compose up

# Deploy to production:
git add .
git commit -m "your change description"
git push origin main
# ↑ This triggers auto-deploy. Done.
```

---

## 🗄️ Database

### Local DB connection details
```
Host:     localhost
Port:     5432
Database: lowkeydrip
Username: lowkeydrip_user
Password: changeme_local
```

Connect with [TablePlus](https://tableplus.com/) or [DBeaver](https://dbeaver.io/) using the above.

### DB Schema
- `products` — all pants with pricing, images, category
- `product_variants` — sizes and stock per product
- `customers` — registered users
- `addresses` — saved delivery addresses
- `orders` — all orders with payment status
- `order_items` — individual items per order
- `subscribers` — email newsletter list
- `drop_alerts` — notify-me requests for specific drops

### Adding a new migration
```bash
# Create new migration file
touch db/migrations/002_add_coupons.sql

# Write your SQL, then apply it:
docker exec -it lowkeydrip_db psql -U lowkeydrip_user -d lowkeydrip -f /docker-entrypoint-initdb.d/002_add_coupons.sql
```

---

## 📁 File Structure

```
lowkeydrip/
├── index.html                    ← Homepage
├── css/style.css                 ← All styles
├── js/
│   ├── main.js                   ← Frontend interactions
│   └── products.js               ← Product data
├── pages/
│   ├── about.html
│   ├── size-guide.html
│   └── faq.html
├── images/
│   ├── products/                 ← Add product images here
│   ├── categories/               ← Category hero images
│   ├── ugc/                      ← Instagram/UGC photos
│   └── icons/favicon.svg
├── nginx/
│   └── nginx.conf                ← Nginx config (gzip, headers, routing)
├── db/
│   └── migrations/
│       └── 001_init.sql          ← DB schema + seed data
├── scripts/
│   ├── ec2-setup.sh              ← Run once on new EC2
│   └── aws-setup.sh              ← Run once from local machine
├── .github/
│   └── workflows/
│       └── deploy.yml            ← GitHub Actions CI/CD
├── Dockerfile                    ← Multi-stage Docker build
├── docker-compose.yml            ← Local development
├── docker-compose.prod.yml       ← Production overrides
├── .env.example                  ← Copy to .env and fill in
├── .gitignore
├── package.json                  ← npm scripts for convenience
└── README.md                     ← This file
```

---

## 🔒 SSL / HTTPS (After DNS Setup)

Once your domain points to EC2:
```bash
# SSH into EC2
ssh -i your-key.pem ubuntu@YOUR_EC2_IP

# Get SSL certificate
sudo certbot certonly --standalone -d lowkeydrip.in -d www.lowkeydrip.in

# Certs will be at:
# /etc/letsencrypt/live/lowkeydrip.in/fullchain.pem
# /etc/letsencrypt/live/lowkeydrip.in/privkey.pem

# Auto-renewal (already handled by certbot)
sudo certbot renew --dry-run
```

---

## 💰 Estimated AWS Costs

| Service | Spec | Monthly Cost |
|---------|------|-------------|
| EC2 t2.micro | Free tier (1 year) | ₹0 → ~₹700 |
| RDS db.t3.micro | Free tier (1 year) | ₹0 → ~₹1,200 |
| ECR | ~1GB storage | ~₹80 |
| Data transfer | ~10GB/month | ~₹700 |
| **Total** | | **~₹0 (first year) → ~₹2,700/mo** |

---

## 📞 Support

- Email: hello@lowkeydrip.in
- Instagram: @lowkeydrip
