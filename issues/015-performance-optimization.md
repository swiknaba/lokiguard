# Performance Optimization and Hardware Support

## Description
Optimize LokiGuard for Raspberry Pi, collect system metrics for hardware sizing, and optionally add LED status indicator.

## OS Note
Per the implementation plan: **Alpine Linux** runs on the Pi inside Docker containers. The container runs in privileged mode with access to host hardware.

## Acceptance Criteria
- [ ] Apply basic Raspberry Pi performance tuning
- [ ] Set container resource limits
- [ ] Shell script collects system metrics (via cron)
- [ ] Dashboard shows metrics with warning thresholds
- [ ] Optional: Single LED for connection status

## System Metrics Collection

### Why Shell Scripts?
Ruby shouldn't be reading `/proc/stat` directly. Proper approach:

1. **Shell script** runs via cron every minute
2. Writes metrics to `/var/run/lokiguard/metrics.json`
3. **Ruby** reads JSON file on API request
4. **Dashboard** displays with warnings

See Issue #013 for the `collect-metrics.sh` script.

### Warning Thresholds

Show warnings on dashboard when thresholds exceeded:

| Metric | Warning | Critical |
|--------|---------|----------|
| CPU % | > 70% | > 90% |
| Memory % | > 80% | > 95% |
| Temperature | > 65°C | > 75°C |
| Load Average | > 2.0 | > 4.0 |

```ruby
# typed: strict
# frozen_string_literal: true

class PerformanceWarningService
  extend T::Sig

  THRESHOLDS = T.let({
    cpu_percent: { warning: 70, critical: 90 },
    memory_percent: { warning: 80, critical: 95 },
    temperature_celsius: { warning: 65, critical: 75 },
    load_average: { warning: 2.0, critical: 4.0 }
  }.freeze, T::Hash[Symbol, T::Hash[Symbol, T.any(Integer, Float)]])

  sig { params(metrics: T::Hash[String, T.untyped]).returns(T::Array[T::Hash[Symbol, String]]) }
  def self.check(metrics)
    warnings = []

    THRESHOLDS.each do |key, thresholds|
      value = metrics[key.to_s]
      next unless value

      if value >= thresholds[:critical]
        warnings << { level: "critical", message: "#{key}: #{value} (critical!)" }
      elsif value >= thresholds[:warning]
        warnings << { level: "warning", message: "#{key}: #{value} (elevated)" }
      end
    end

    warnings
  end
end
```

### Hardware Sizing Guide

| Pi Model | RAM | Expected Performance |
|----------|-----|---------------------|
| Pi 4 (2GB) | 2GB | Minimal - may struggle with high traffic |
| Pi 4 (4GB) | 4GB | **Recommended** - good balance |
| Pi 4 (8GB) | 8GB | Overkill unless many devices |
| Pi 5 (4GB+) | 4-8GB | Excellent - best performance |

## Performance Tuning

### Raspberry Pi Optimizations
```bash
#!/bin/sh
# performance-tuning.sh - Run once at setup

# Reduce GPU memory (headless - no display needed)
# Note: Only works on Raspberry Pi OS, not Alpine
# For Alpine in Docker, GPU memory is already minimal

# Network buffer tuning for VPN throughput
sysctl -w net.core.rmem_max=262144
sysctl -w net.core.wmem_max=262144
sysctl -w net.ipv4.tcp_window_scaling=1

# Reduce swappiness (helps with SD card longevity)
sysctl -w vm.swappiness=10

# Persist settings
cat >> /etc/sysctl.conf << EOF
net.core.rmem_max=262144
net.core.wmem_max=262144
net.ipv4.tcp_window_scaling=1
vm.swappiness=10
EOF

echo "Performance tuning applied"
```

### Docker Resource Limits
```yaml
# docker-compose.yml
services:
  lokiguard-router:
    deploy:
      resources:
        limits:
          memory: 512M
        reservations:
          memory: 256M
```

## LED Status Indicator (Optional)

### Single LED (GPIO 18)
- **Solid on**: VPN connected
- **Blinking**: Connecting or error
- **Off**: Not running

### Implementation
```bash
#!/bin/sh
# led-status.sh

LED_PIN=18
GPIO_PATH="/sys/class/gpio/gpio$LED_PIN"

# Export GPIO if needed
if [ ! -d "$GPIO_PATH" ]; then
  echo $LED_PIN > /sys/class/gpio/export
  sleep 0.1
  echo "out" > "$GPIO_PATH/direction"
fi

case "$1" in
  on)
    echo "1" > "$GPIO_PATH/value"
    ;;
  off)
    echo "0" > "$GPIO_PATH/value"
    ;;
  blink)
    while true; do
      echo "1" > "$GPIO_PATH/value"
      sleep 0.5
      echo "0" > "$GPIO_PATH/value"
      sleep 0.5
    done
    ;;
esac
```

## Alternative: node_exporter (Future)

For more sophisticated monitoring later:

```yaml
# Optional: Add to docker-compose.yml
services:
  node-exporter:
    image: prom/node-exporter:latest
    container_name: node-exporter
    restart: always
    volumes:
      - /proc:/host/proc:ro
      - /sys:/host/sys:ro
      - /:/rootfs:ro
    command:
      - '--path.procfs=/host/proc'
      - '--path.sysfs=/host/sys'
      - '--path.rootfs=/rootfs'
    ports:
      - "9100:9100"
```

This exposes Prometheus-compatible metrics at `:9100/metrics` for future Grafana integration.

## Files to Create
- `mobile-router/scripts/performance-tuning.sh`
- `mobile-router/scripts/led-status.sh` (optional)
- `mobile-router/web-dashboard/services/performance_warning_service.rb`
- Update dashboard to show warnings

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #013 (Logging and Monitoring System)

## Priority
Low

## Labels
`enhancement`, `performance`, `hardware`, `raspberry-pi`, `metrics`, `phase-4`
