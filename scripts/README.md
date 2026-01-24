# LokiGuard Scripts

## Build & Deploy

### Mobile Router (Raspberry Pi)

```bash
./scripts/build-mobile-router.sh      # Build ARM64 image
./scripts/deploy-mobile-router.sh     # Deploy to lokiguard.local
```

### Exit Node (Hetzner)

```bash
./scripts/deploy-exit-node.sh         # Deploy to exit.example.com
```

## Initial Setup

```bash
# 1. Flash SD card
cp scripts/.env.example scripts/.env  # Edit with WiFi credentials
sudo ./scripts/setup_sd_card.sh

# 2. Setup Pi (run ON the Pi after first boot)
ssh admin@lokiguard.local
./lokiguard/scripts/setup_pi.sh

# 3. Build and deploy
./scripts/build-mobile-router.sh
./scripts/deploy-mobile-router.sh
```

## Servers

| Component | Host | Dashboard |
|-----------|------|-----------|
| Mobile Router | lokiguard.local | http://192.168.4.1:8080 |
| Exit Node | exit.example.com | http://exit.example.com:8080 |
