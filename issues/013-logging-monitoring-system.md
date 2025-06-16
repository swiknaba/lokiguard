# Logging and Monitoring System

## Description
Implement comprehensive logging and monitoring system for LokiGuard with centralized log collection, performance metrics, and alerting capabilities.

## Acceptance Criteria
- [ ] Set up centralized logging for all components
- [ ] Implement performance metrics collection
- [ ] Create log rotation and retention policies
- [ ] Add real-time log viewing in dashboard
- [ ] Implement alerting for critical events
- [ ] Add system health monitoring
- [ ] Create log analysis and reporting
- [ ] Support log export and backup

## Technical Requirements

### Logging Framework
- Structured JSON logging format
- Separate log levels (DEBUG, INFO, WARN, ERROR)
- Component-specific log files
- Centralized log aggregation
- Log rotation and compression
- Configurable retention periods

### Metrics Collection
- System metrics (CPU, memory, disk, network)
- VPN connection metrics (latency, speed, uptime)
- Application metrics (API response times, error rates)
- Custom business metrics (failover events, user actions)
- Historical data storage and aggregation

### Monitoring Components
- Health check monitoring
- Performance threshold alerting
- Anomaly detection
- Connection quality monitoring
- Security event monitoring

## Implementation Details

### Log Configuration
```yaml
# logging.yml
logging:
  level: INFO
  format: json
  output: file
  rotation:
    max_size: 10MB
    max_files: 5
    compress: true

  loggers:
    system:
      file: /var/log/lokiguard/system.log
      level: INFO

    vpn:
      file: /var/log/lokiguard/vpn.log
      level: DEBUG

    security:
      file: /var/log/lokiguard/security.log
      level: WARN

    api:
      file: /var/log/lokiguard/api.log
      level: INFO
```

### Ruby Logging Service
```ruby
# typed: strict
# frozen_string_literal: true

class LoggingService
  extend T::Sig

  sig { params(level: String, message: String, context: T::Hash[String, T.untyped]).void }
  def self.log(level:, message:, context: {})
    log_entry = {
      timestamp: Time.now.iso8601,
      level: level,
      message: message,
      component: "lokiguard",
      context: context
    }

    write_log(log_entry)
  end

  sig { params(message: String, context: T::Hash[String, T.untyped]).void }
  def self.info(message:, context: {})
    log(level: "INFO", message: message, context: context)
  end

  sig { params(message: String, context: T::Hash[String, T.untyped]).void }
  def self.error(message:, context: {})
    log(level: "ERROR", message: message, context: context)
  end

  sig { params(message: String, context: T::Hash[String, T.untyped]).void }
  def self.security(message:, context: {})
    log(level: "SECURITY", message: message, context: context)
  end

  private

  sig { params(log_entry: T::Hash[String, T.untyped]).void }
  def self.write_log(log_entry)
    # Write to appropriate log file
    # Send to centralized logging if configured
  end
end
```

### Metrics Collection Service
```ruby
# typed: strict
# frozen_string_literal: true

class MetricsService
  extend T::Sig

  sig { params(metric_name: String, value: T.any(Integer, Float), tags: T::Hash[String, String]).void }
  def self.gauge(metric_name:, value:, tags: {})
    # Record gauge metric
    write_metric(type: "gauge", name: metric_name, value: value, tags: tags)
  end

  sig { params(metric_name: String, tags: T::Hash[String, String]).void }
  def self.counter(metric_name:, tags: {})
    # Increment counter metric
    write_metric(type: "counter", name: metric_name, value: 1, tags: tags)
  end

  sig { params(metric_name: String, duration: Float, tags: T::Hash[String, String]).void }
  def self.timing(metric_name:, duration:, tags: {})
    # Record timing metric
    write_metric(type: "timing", name: metric_name, value: duration, tags: tags)
  end

  private

  sig { params(type: String, name: String, value: T.any(Integer, Float), tags: T::Hash[String, String]).void }
  def self.write_metric(type:, name:, value:, tags:)
    # Write metric to storage
    # Update real-time dashboard
  end
end
```

### System Monitoring
```bash
#!/bin/bash
# system-monitor.sh - Collect system metrics

# CPU usage
cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)

# Memory usage
memory_info=$(free -m | awk 'NR==2{printf "%.1f", $3*100/$2}')

# Disk usage
disk_usage=$(df -h / | awk 'NR==2{print $5}' | cut -d'%' -f1)

# Temperature (Raspberry Pi)
temp=$(vcgencmd measure_temp | cut -d'=' -f2 | cut -d"'" -f1)

# Network interfaces
interfaces=$(ip -o link show | awk -F': ' '{print $2}' | grep -v lo)

# Send to metrics service
curl -X POST "http://localhost:8080/api/metrics" \
  -H "Content-Type: application/json" \
  -d '{
    "cpu_usage": '$cpu_usage',
    "memory_usage": '$memory_info',
    "disk_usage": '$disk_usage',
    "temperature": '$temp'
  }'
```

### VPN Monitoring
```ruby
# typed: strict
# frozen_string_literal: true

class VpnMonitoringService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Collect VPN metrics
    wireguard_stats = collect_wireguard_stats
    v2ray_stats = collect_v2ray_stats

    # Log metrics
    LoggingService.info(
      message: "VPN metrics collected",
      context: {
        wireguard: wireguard_stats,
        v2ray: v2ray_stats
      }
    )

    # Send to metrics service
    MetricsService.gauge(metric_name: "vpn.latency", value: wireguard_stats[:latency])
    MetricsService.gauge(metric_name: "vpn.speed", value: wireguard_stats[:speed])

    Kirei::Services::Result.success(data: { wireguard: wireguard_stats, v2ray: v2ray_stats })
  end

  private

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.collect_wireguard_stats
    # Parse wg show output
    # Measure latency and throughput
  end

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.collect_v2ray_stats
    # Parse V2Ray stats API
    # Measure connection quality
  end
end
```

### Dashboard Log Viewer
```ruby
# typed: strict
# frozen_string_literal: true

class LogViewerService
  extend T::Sig

  sig { params(component: String, level: String, limit: Integer).returns(Kirei::Services::Result) }
  def self.call(component:, level: "INFO", limit: 100)
    # Read log files
    # Filter by component and level
    # Return formatted log entries

    logs = read_logs(component: component, level: level, limit: limit)
    Kirei::Services::Result.success(data: logs)
  end

  private

  sig { params(component: String, level: String, limit: Integer).returns(T::Array[T::Hash[String, T.untyped]]) }
  def self.read_logs(component:, level:, limit:)
    # Parse JSON log files
    # Apply filters
    # Return recent entries
  end
end
```

### Alerting System
```ruby
# typed: strict
# frozen_string_literal: true

class AlertingService
  extend T::Sig

  sig { params(alert_type: String, message: String, severity: String).void }
  def self.send_alert(alert_type:, message:, severity: "warning")
    # Send alerts via configured channels
    # Log alert event

    LoggingService.error(
      message: "Alert triggered",
      context: {
        type: alert_type,
        message: message,
        severity: severity
      }
    )

    # Future: Send to external services (email, Slack, etc.)
  end
end
```

## Log Retention Policy
```bash
#!/bin/bash
# log-cleanup.sh - Automated log cleanup

# Remove logs older than 30 days
find /var/log/lokiguard -name "*.log" -mtime +30 -delete

# Compress logs older than 7 days
find /var/log/lokiguard -name "*.log" -mtime +7 -exec gzip {} \;

# Rotate current logs if they're larger than 50MB
for log in /var/log/lokiguard/*.log; do
  if [ $(stat -f%z "$log" 2>/dev/null || stat -c%s "$log") -gt 52428800 ]; then
    mv "$log" "${log}.$(date +%Y%m%d_%H%M%S)"
    touch "$log"
  fi
done
```

## Files to Create
- `mobile-router/config/logging.yml`
- `mobile-router/web-dashboard/services/logging_service.rb`
- `mobile-router/web-dashboard/services/metrics_service.rb`
- `mobile-router/web-dashboard/services/vpn_monitoring_service.rb`
- `mobile-router/web-dashboard/services/log_viewer_service.rb`
- `mobile-router/web-dashboard/services/alerting_service.rb`
- `mobile-router/scripts/system-monitor.sh`
- `mobile-router/scripts/log-cleanup.sh`
- `mobile-router/web-dashboard/views/logs.erb`
- `mobile-router/web-dashboard/public/log-viewer.js`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)

## Priority
Medium

## Labels
`enhancement`, `logging`, `monitoring`, `metrics`, `phase-4`
