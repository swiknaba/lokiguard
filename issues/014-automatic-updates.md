# Automatic Update System

## Description
Provide a simple way to update LokiGuard containers with minimal downtime.

## Acceptance Criteria
- [ ] Document manual update procedure
- [ ] Create update script with basic safety checks
- [ ] Show current version on dashboard
- [ ] Notify user when update available (optional)

## Update Procedure

### Manual Update (Recommended for v1)
```bash
# SSH to exit node or mobile router
cd /opt/lokiguard

# Pull latest images
docker compose pull

# Restart with new images
docker compose up -d

# Verify health
docker compose ps
curl http://localhost:8080/healthz
```

### Simple Update Script
```bash
#!/bin/bash
# update.sh - Update LokiGuard

set -e

echo "Updating LokiGuard..."

# Pull new images
docker compose pull

# Restart
docker compose up -d

# Wait and check health
sleep 10
if curl -f http://localhost:8080/healthz; then
  echo "Update successful!"
else
  echo "Warning: Health check failed after update"
fi
```

### Version Display
- Show version in dashboard footer
- Version from environment variable or git tag

### Update Check (Optional)
```bash
#!/bin/bash
# check-update.sh

CURRENT=$(cat /opt/lokiguard/VERSION)
LATEST=$(curl -s https://api.github.com/repos/lokiguard/lokiguard/releases/latest | jq -r .tag_name)

if [ "$CURRENT" != "$LATEST" ]; then
  echo "Update available: $CURRENT → $LATEST"
fi
```

## Files to Create
- `update.sh`
- `check-update.sh` (optional)
- `VERSION` file

## Future Enhancements (Not v1)
- Automatic rollback on failure
- Scheduled update windows
- One-click update from dashboard
- A/B deployment

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)

## Priority
Low

## Labels
`enhancement`, `updates`, `maintenance`, `phase-4`
