# SSH Bastion

A hardened SSH server for secure remote management of the Exit Node.

## Contents
*   **Dockerfile**: Base image setup with minimal packages.
*   **sshd_config**: Hardened configuration (no root login, key-only auth, non-standard port).
*   **authorized_keys**: Setup for injecting admin public keys.
*   **Fail2Ban**: Configuration to ban repeated failed login attempts.
