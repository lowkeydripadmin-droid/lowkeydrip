# ============================================
# LOWKEY DRIP — Dockerfile
# Multi-stage build: lightweight production image
# ============================================

# ---------- STAGE 1: Build ----------
FROM node:20-alpine AS builder

WORKDIR /app

# Copy package files first (better layer caching)
COPY package*.json ./
RUN npm ci --only=production

# Copy all source files
COPY . .

# ---------- STAGE 2: Production ----------
FROM nginx:1.25-alpine AS production

# Remove default nginx config
RUN rm /etc/nginx/conf.d/default.conf

# Copy our custom nginx config
COPY nginx/nginx.conf /etc/nginx/conf.d/app.conf

# Copy built site files into nginx serving directory
COPY --from=builder /app /usr/share/nginx/html

# Expose port 80
EXPOSE 80

# Healthcheck — AWS will use this
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD wget -qO- http://localhost/health || exit 1

CMD ["nginx", "-g", "daemon off;"]
