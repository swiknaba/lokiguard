#!/bin/bash
set -e

echo "=== LokiGuard SSH Bastion ==="

# Check for authorized_keys
if [ ! -f /home/lokiguard/.ssh/authorized_keys ] || [ ! -s /home/lokiguard/.ssh/authorized_keys ]; then
    echo "WARNING: No authorized_keys file found!"
    echo "SSH login will not be possible until you add public keys."
    echo "Mount your authorized_keys file to /home/lokiguard/.ssh/authorized_keys"
fi

# Fix permissions
chmod 600 /home/lokiguard/.ssh/authorized_keys 2>/dev/null || true
chown -R lokiguard:lokiguard /home/lokiguard/.ssh

# Start fail2ban
echo "Starting fail2ban..."
fail2ban-server -b || true

# Start SSH server
echo "Starting SSH server on port 2222..."
echo "=================================="

exec /usr/sbin/sshd -D -e
