# SSH Bastion Jump Host Setup

## Description
Create a hardened SSH bastion container for exit nodes that provides secure remote management access, supporting key-based authentication only on a non-default port.

## Acceptance Criteria
- [ ] Create Docker container for SSH bastion service
- [ ] Configure key-based authentication only (no passwords)
- [ ] Use non-default SSH port (2222)
- [ ] Implement SSH hardening best practices
- [ ] Create user management for authorized keys
- [ ] Add fail2ban or equivalent brute-force protection
- [ ] Configure connection logging and audit trail
- [ ] Document emergency access procedures

## Technical Requirements

### SSH Server Configuration
```sshd_config
# /etc/ssh/sshd_config
Port 2222
Protocol 2
PermitRootLogin no
PasswordAuthentication no
PubkeyAuthentication yes
AuthorizedKeysFile .ssh/authorized_keys
PermitEmptyPasswords no
X11Forwarding no
AllowTcpForwarding yes          # Needed for jump host functionality
GatewayPorts no
ClientAliveInterval 300
ClientAliveCountMax 2
MaxAuthTries 3
LoginGraceTime 30
UseDNS no                        # Faster login
```

### Container Features
- Alpine Linux base for minimal attack surface
- SSH server (OpenSSH)
- Fail2ban for brute-force protection
- Connection logging to container stdout
- Health check endpoint
- Automatic key rotation support (future)

### Firewall Integration
```bash
# Allow SSH bastion port only
iptables -A INPUT -p tcp --dport 2222 -j ACCEPT
# Rate limiting for SSH
iptables -A INPUT -p tcp --dport 2222 -m state --state NEW -m recent --set
iptables -A INPUT -p tcp --dport 2222 -m state --state NEW -m recent --update --seconds 60 --hitcount 4 -j DROP
```

### Jump Host Usage
```bash
# Connect through bastion to internal services
ssh -J user@exit-node:2222 internal-service

# ProxyJump in SSH config
Host exit-node-internal
    ProxyJump bastion@exit-node:2222
```

## Files to Create
- `exit-node/bastion-ssh/Dockerfile`
- `exit-node/bastion-ssh/sshd_config`
- `exit-node/bastion-ssh/entrypoint.sh`
- `exit-node/bastion-ssh/fail2ban/jail.local`
- `docs/ssh-access.md`

## Security Considerations
- No password authentication ever
- Port knocking (optional enhancement)
- IP allowlisting (if static admin IPs known)
- Session timeout enforcement
- Audit logging for all connections

## Dependencies
- Issue #001 (Project Structure Setup)
- Issue #002 (Exit Node Docker Compose Setup)

## Priority
Medium

## Labels
`security`, `ssh`, `infrastructure`, `phase-2`
