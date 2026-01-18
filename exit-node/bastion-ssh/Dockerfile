FROM alpine:3.23

LABEL maintainer="LokiGuard"
LABEL description="Hardened SSH Bastion for LokiGuard Exit Node"

# Install OpenSSH and fail2ban
RUN apk add --no-cache \
    openssh-server \
    fail2ban \
    bash \
    && mkdir -p /var/run/sshd \
    && mkdir -p /var/log/fail2ban \
    && ssh-keygen -A

# Create non-root user for SSH access
RUN adduser -D -s /bin/bash lokiguard \
    && mkdir -p /home/lokiguard/.ssh \
    && chmod 700 /home/lokiguard/.ssh \
    && chown -R lokiguard:lokiguard /home/lokiguard

# Copy configuration
COPY sshd_config /etc/ssh/sshd_config
COPY fail2ban/jail.local /etc/fail2ban/jail.local
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 2222/tcp

ENTRYPOINT ["/entrypoint.sh"]
