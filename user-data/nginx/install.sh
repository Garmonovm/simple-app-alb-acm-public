#!/bin/bash
set -euxo pipefail
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "[$(date)] === Starting nginx installation ==="

# Update package cache
echo "[$(date)] Updating dnf cache..."
dnf update -y || { echo "ERROR: dnf update failed"; exit 1; }

# Install nginx
echo "[$(date)] Installing nginx..."
dnf install -y nginx || { echo "ERROR: nginx installation failed"; exit 1; }

# Verify nginx binary exists and is executable
echo "[$(date)] Verifying nginx installation..."
if [ ! -x /usr/sbin/nginx ]; then
  echo "ERROR: nginx binary not found or not executable"
  exit 1
fi
echo "SUCCESS: nginx binary verified at /usr/sbin/nginx"

# Verify nginx version
echo "[$(date)] nginx version: $(/usr/sbin/nginx -v 2>&1)"

# Create nginx health check endpoint on port 8080
echo "[$(date)] Creating nginx health check config..."
mkdir -p /etc/nginx/conf.d
cat > /etc/nginx/conf.d/health.conf <<'NGINX'
server {
  listen 8080;
  location / {
    return 200 "payment-app-works";
    add_header Content-Type text/plain;
  }
}
NGINX

# Verify nginx configuration
echo "[$(date)] Testing nginx configuration..."
/usr/sbin/nginx -t || { echo "ERROR: nginx config validation failed"; exit 1; }
echo "SUCCESS: nginx configuration is valid"

# Enable nginx service
echo "[$(date)] Enabling nginx service..."
systemctl enable nginx || { echo "ERROR: Failed to enable nginx"; exit 1; }

# Start nginx service
echo "[$(date)] Starting nginx service..."
systemctl start nginx || { echo "ERROR: Failed to start nginx"; exit 1; }

# Wait for nginx to be ready
echo "[$(date)] Waiting for nginx to start..."
sleep 2

# Verify nginx is running
echo "[$(date)] Verifying nginx is running..."
if ! systemctl is-active --quiet nginx; then
  echo "ERROR: nginx service is not running"
  systemctl status nginx
  exit 1
fi
echo "SUCCESS: nginx is running"

# Test health endpoint locally
echo "[$(date)] Testing health endpoint..."
if curl -s http://localhost:8080/ | grep -q "payment-app-works"; then
  echo "SUCCESS: Health endpoint is working"
else
  echo "ERROR: Health endpoint not responding correctly"
  exit 1
fi

echo "[$(date)] === nginx installation and verification complete ==="
