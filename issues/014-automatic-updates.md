# Automatic Update System

## Description
Implement automatic update system for Docker containers and system components with rollback capabilities and update scheduling.

## Acceptance Criteria
- [ ] Check for updated Docker images on boot
- [ ] Implement safe update mechanism with rollback
- [ ] Add update scheduling and timing controls
- [ ] Create update notification system
- [ ] Support manual update triggering via dashboard
- [ ] Implement update verification and health checks
- [ ] Add update history and rollback functionality
- [ ] Support emergency update mechanisms

## Technical Requirements

### Update Strategy
- Check for updates on container startup
- Download updates in background
- Apply updates during maintenance windows
- Verify system health after updates
- Automatic rollback on failure
- Preserve user configuration during updates

### Safety Mechanisms
- Health checks before and after updates
- Configuration backup before updates
- Rollback to previous version on failure
- User notification of update status
- Manual approval for critical updates
- Emergency update bypass for security fixes

## Implementation Details

### Update Service
```ruby
# typed: strict
# frozen_string_literal: true

class UpdateService
  extend T::Sig

  sig { params(force: T::Boolean).returns(Kirei::Services::Result) }
  def self.call(force: false)
    # Check for available updates
    # Download new images
    # Apply updates safely
    # Verify system health
    # Rollback if needed
  end

  private

  sig { returns(T::Array[String]) }
  def self.check_available_updates
    # Query Docker registry for new image versions
    # Compare with current versions
    # Return list of available updates
  end

  sig { params(image: String).returns(T::Boolean) }
  def self.download_update(image)
    # Pull new Docker image
    # Verify image integrity
    # Return success/failure
  end

  sig { params(image: String).returns(T::Boolean) }
  def self.apply_update(image)
    # Stop current container
    # Backup current configuration
    # Start new container
    # Verify health
    # Return success/failure
  end

  sig { params(image: String).returns(T::Boolean) }
  def self.rollback_update(image)
    # Stop failed container
    # Restore previous version
    # Restore configuration
    # Verify health
    # Return success/failure
  end
end
```

### Update Check Script
```bash
#!/bin/bash
# update-check.sh - Check for container updates

CURRENT_VERSION=$(docker inspect lokiguard-router --format='{{.Config.Image}}')
LATEST_VERSION=$(docker pull lokiguard-router:latest 2>/dev/null && docker inspect lokiguard-router:latest --format='{{.Id}}')

if [ "$CURRENT_VERSION" != "$LATEST_VERSION" ]; then
    echo "Update available: $CURRENT_VERSION -> $LATEST_VERSION"

    # Notify dashboard of available update
    curl -X POST "http://localhost:8080/api/updates/notify" \
      -H "Content-Type: application/json" \
      -d '{
        "current": "'$CURRENT_VERSION'",
        "latest": "'$LATEST_VERSION'",
        "available": true
      }'
else
    echo "No updates available"
fi
```

### Safe Update Script
```bash
#!/bin/bash
# safe-update.sh - Safely update containers

set -e

IMAGE_NAME="lokiguard-router"
BACKUP_TAG="backup-$(date +%Y%m%d_%H%M%S)"

# Create backup of current container
docker tag $IMAGE_NAME:latest $IMAGE_NAME:$BACKUP_TAG

# Create configuration backup
cp -r /opt/lokiguard/config /opt/lokiguard/config.backup

# Pull new image
docker pull $IMAGE_NAME:latest

# Test new container
docker run --rm --name test-update $IMAGE_NAME:latest /bin/sh -c "echo 'Container starts successfully'"

if [ $? -eq 0 ]; then
    echo "New container verified, applying update..."

    # Stop current container
    docker-compose down

    # Start with new image
    docker-compose up -d

    # Wait for health check
    sleep 30

    # Verify health
    if curl -f http://localhost:8080/healthz; then
        echo "Update successful"
        # Clean up old backup after 24 hours
        echo "docker rmi $IMAGE_NAME:$BACKUP_TAG" | at now + 24 hours
    else
        echo "Health check failed, rolling back..."
        docker-compose down
        docker tag $IMAGE_NAME:$BACKUP_TAG $IMAGE_NAME:latest
        docker-compose up -d
        echo "Rollback completed"
    fi
else
    echo "New container failed verification, aborting update"
    docker rmi $IMAGE_NAME:latest
    docker tag $IMAGE_NAME:$BACKUP_TAG $IMAGE_NAME:latest
fi
```

### Update Configuration
```yaml
# updates.yml
updates:
  enabled: true
  check_interval: 24h              # Check for updates every 24 hours
  auto_apply: false                # Manual approval required
  maintenance_window:
    start: "02:00"                 # 2 AM local time
    end: "04:00"                   # 4 AM local time
    days: ["sunday", "wednesday"]  # Maintenance days

  notifications:
    available: true                # Notify when updates available
    applied: true                  # Notify when updates applied
    failed: true                   # Notify when updates fail

  rollback:
    enabled: true                  # Enable automatic rollback
    health_check_timeout: 300      # 5 minutes
    keep_backups: 3                # Keep 3 backup versions

  emergency:
    enabled: true                  # Allow emergency updates
    bypass_maintenance_window: true # Skip maintenance window for security updates
```

### Dashboard Integration
```ruby
# typed: strict
# frozen_string_literal: true

class UpdatesController < ApplicationController
  extend T::Sig

  sig { void }
  def index
    # Show update status and history
    @updates = UpdateHistoryService.call.data
    @available_updates = CheckUpdatesService.call.data
  end

  sig { void }
  def apply
    # Apply pending updates
    result = UpdateService.call(force: false)

    if result.success?
      redirect_to "/updates", notice: "Update applied successfully"
    else
      redirect_to "/updates", alert: "Update failed: #{result.error}"
    end
  end

  sig { void }
  def rollback
    # Rollback to previous version
    result = RollbackService.call(version: params[:version])

    if result.success?
      redirect_to "/updates", notice: "Rollback completed successfully"
    else
      redirect_to "/updates", alert: "Rollback failed: #{result.error}"
    end
  end
end
```

### Update History Service
```ruby
# typed: strict
# frozen_string_literal: true

class UpdateHistoryService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Read update history from logs
    # Parse update events
    # Return formatted history

    history = read_update_history
    Kirei::Services::Result.success(data: history)
  end

  private

  sig { returns(T::Array[T::Hash[String, T.untyped]]) }
  def self.read_update_history
    # Parse update log files
    # Extract update events
    # Format for display
  end
end
```

### Update Notification System
```ruby
# typed: strict
# frozen_string_literal: true

class UpdateNotificationService
  extend T::Sig

  sig { params(type: String, message: String, details: T::Hash[String, T.untyped]).void }
  def self.notify(type:, message:, details: {})
    # Send update notifications
    # Log notification event
    # Update dashboard status

    LoggingService.info(
      message: "Update notification sent",
      context: {
        type: type,
        message: message,
        details: details
      }
    )

    # Send to WebSocket clients
    WebSocketService.broadcast({
      type: "update_notification",
      message: message,
      details: details
    })
  end
end
```

## Update Types

### Regular Updates
- Application updates
- Security patches
- Feature enhancements
- Bug fixes
- Configuration updates

### Emergency Updates
- Critical security vulnerabilities
- System stability fixes
- Bypass normal update windows
- Immediate application
- Enhanced monitoring

### System Updates
- Alpine Linux packages
- System libraries
- Kernel updates (requires reboot)
- Hardware drivers
- Boot configuration

## Files to Create
- `mobile-router/web-dashboard/services/update_service.rb`
- `mobile-router/web-dashboard/services/update_history_service.rb`
- `mobile-router/web-dashboard/services/update_notification_service.rb`
- `mobile-router/web-dashboard/controllers/updates_controller.rb`
- `mobile-router/scripts/update-check.sh`
- `mobile-router/scripts/safe-update.sh`
- `mobile-router/config/updates.yml`
- `mobile-router/web-dashboard/views/updates.erb`
- `mobile-router/web-dashboard/public/updates.js`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)
- Issue #013 (Logging and Monitoring System)

## Priority
Medium

## Labels
`enhancement`, `updates`, `maintenance`, `docker`, `phase-4`
