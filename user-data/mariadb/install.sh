#!/bin/bash
set -euxo pipefail
exec > >(tee /var/log/user-data.log)
exec 2>&1

echo "[$(date)] === Starting MariaDB installation ==="

# Update package cache
echo "[$(date)] Updating dnf cache..."
dnf update -y || { echo "ERROR: dnf update failed"; exit 1; }

# Install MariaDB
echo "[$(date)] Installing mariadb105-server..."
dnf install -y mariadb105-server || { echo "ERROR: mariadb105-server installation failed"; exit 1; }

# Verify MariaDB binary exists
echo "[$(date)] Verifying MariaDB installation..."
if [ ! -f /usr/sbin/mysqld ]; then
  echo "ERROR: mysqld binary not found"
  exit 1
fi
echo "SUCCESS: mysqld binary verified at /usr/sbin/mysqld"

# Verify mysql client is available
if [ ! -f /usr/bin/mysql ]; then
  echo "ERROR: mysql client not found"
  exit 1
fi
echo "SUCCESS: mysql client verified"

# Enable MariaDB service
echo "[$(date)] Enabling MariaDB service..."
systemctl enable mariadb || { echo "ERROR: Failed to enable mariadb"; exit 1; }

# Start MariaDB service
echo "[$(date)] Starting MariaDB service..."
systemctl start mariadb || { echo "ERROR: Failed to start mariadb"; exit 1; }

# Wait for MariaDB to be ready
echo "[$(date)] Waiting for MariaDB to start..."
sleep 3

# Verify MariaDB is running
echo "[$(date)] Verifying MariaDB is running..."
if ! systemctl is-active --quiet mariadb; then
  echo "ERROR: MariaDB service is not running"
  systemctl status mariadb
  exit 1
fi
echo "SUCCESS: MariaDB is running"

# Test MariaDB connectivity
echo "[$(date)] Testing MariaDB connectivity..."
timeout 30 bash -c 'until mysqladmin ping --silent; do sleep 1; done' || {
  echo "ERROR: MariaDB failed to respond to ping"
  exit 1
}
echo "SUCCESS: MariaDB is responding to queries"

# Secure MariaDB installation
echo "[$(date)] Securing MariaDB installation..."
mysql -e "DELETE FROM mysql.user WHERE User='';" || { echo "ERROR: Failed to secure MariaDB"; exit 1; }
mysql -e "DROP DATABASE IF EXISTS test;" || { echo "ERROR: Failed to drop test database"; exit 1; }
echo "SUCCESS: MariaDB cleaned up"
