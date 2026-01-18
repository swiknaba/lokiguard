# Logging and Monitoring System

## Description
Implement logging using Kirei's built-in capabilities, plus lightweight system metrics collection using proper tools (not Ruby).

## OS and Architecture

Per the implementation plan:
- **OS**: Alpine Linux (on both Pi and exit nodes)
- **Container**: All services run inside Docker
- **Container is privileged**: Has access to host metrics

## Acceptance Criteria
- [ ] Use Kirei's built-in logging throughout all Ruby services
- [ ] Configure file-based log output
- [ ] Log important events (mode changes, failovers, errors)
- [ ] Collect Pi system metrics using proper tools (shell scripts)
- [ ] Expose metrics via simple API endpoint (read from files)
- [ ] Display system metrics on dashboard

## Logging: Kirei Built-in

Use Kirei's logging for application events:

```ruby
# typed: strict
# frozen_string_literal: true

# Usage in services
Kirei::Logging.logger.info("Mode switched to fast")
Kirei::Logging.logger.error("VPN connection failed")
```

Kirei logs to stdout by default, which Docker captures. Can also configure file output.

## System Metrics: Shell Scripts (NOT Ruby)

Ruby shouldn't be reading `/proc/stat`. Use proper shell scripts called via cron:

### Metrics Collection Script
```bash
#!/bin/sh
# /opt/lokiguard/scripts/collect-metrics.sh
# Runs every minute via cron, writes to JSON file

METRICS_FILE="/var/run/lokiguard/metrics.json"

# CPU usage (percentage)
CPU=$(top -bn1 | grep "CPU:" | awk '{print 100-$8}' | head -1)
# Fallback for different top versions
if [ -z "$CPU" ]; then
  CPU=$(grep 'cpu ' /proc/stat | awk '{usage=($2+$4)*100/($2+$4+$5)} END {printf "%.1f", usage}')
fi

# Memory (MB and percentage)
MEM_TOTAL=$(grep MemTotal /proc/meminfo | awk '{print int($2/1024)}')
MEM_AVAIL=$(grep MemAvailable /proc/meminfo | awk '{print int($2/1024)}')
MEM_USED=$((MEM_TOTAL - MEM_AVAIL))
MEM_PERCENT=$(awk "BEGIN {printf \"%.1f\", $MEM_USED/$MEM_TOTAL*100}")

# Temperature (Raspberry Pi specific)
if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
  TEMP=$(awk '{printf "%.1f", $1/1000}' /sys/class/thermal/thermal_zone0/temp)
else
  TEMP="0"
fi

# Load average
LOAD=$(cut -d' ' -f1 /proc/loadavg)

# Uptime (seconds)
UPTIME=$(cut -d'.' -f1 /proc/uptime)

# Disk usage (percentage)
DISK=$(df / | tail -1 | awk '{print $5}' | tr -d '%')

# Write JSON
cat > "$METRICS_FILE" << EOF
{
  "timestamp": "$(date -Iseconds)",
  "cpu_percent": $CPU,
  "memory_used_mb": $MEM_USED,
  "memory_total_mb": $MEM_TOTAL,
  "memory_percent": $MEM_PERCENT,
  "temperature_celsius": $TEMP,
  "load_average": $LOAD,
  "uptime_seconds": $UPTIME,
  "disk_percent": $DISK
}
EOF

# Also append to CSV for historical analysis
echo "$(date -Iseconds),$CPU,$MEM_PERCENT,$TEMP,$LOAD" >> /var/log/lokiguard/metrics.csv
```

### Cron Entry (inside container or on host)
```
* * * * * /opt/lokiguard/scripts/collect-metrics.sh
```

### Ruby: Just Read the File

The Ruby app doesn't collect metrics - it just reads what the shell script wrote:

```ruby
# typed: strict
# frozen_string_literal: true

class SystemMetricsService
  extend T::Sig

  METRICS_FILE = "/var/run/lokiguard/metrics.json"

  sig { returns(Kirei::Services::Result) }
  def self.call
    if File.exist?(METRICS_FILE)
      metrics = JSON.parse(File.read(METRICS_FILE))
      Kirei::Services::Result.success(data: metrics)
    else
      Kirei::Services::Result.failure(error: "Metrics not available yet")
    end
  end
end
```

### Dashboard Endpoint
```ruby
# GET /api/system-metrics
get "/api/system-metrics" do
  result = SystemMetricsService.call
  if result.success?
    json result.data
  else
    status 503
    json({ error: result.error })
  end
end
```

## Why This Approach?

| Approach | Problem |
|----------|---------|
| Ruby reading `/proc/*` | Wrong tool for the job, adds complexity |
| Per-request collection | Wasteful, slow |
| Background Ruby thread | Memory overhead, harder to debug |
| **Cron + shell script** | ✅ Simple, reliable, Unix way |

## Alternative: Existing Tools

For more sophisticated monitoring (future enhancement):

| Tool | Description | Overhead |
|------|-------------|----------|
| **node_exporter** | Prometheus metrics exporter | ~10MB RAM |
| **Monit** | Lightweight monitoring | ~5MB RAM |
| **Telegraf** | Metrics agent | ~30MB RAM |
| **Built-in `docker stats`** | Container metrics | 0 overhead |

For v1, the simple shell script approach is sufficient. Add node_exporter later if needed.

## Log Rotation

```
# /etc/logrotate.d/lokiguard
/var/log/lokiguard/*.log /var/log/lokiguard/*.csv {
    daily
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    size 10M
}
```

## Files to Create
- `mobile-router/scripts/collect-metrics.sh`
- `mobile-router/web-dashboard/services/system_metrics_service.rb`
- Add `/api/system-metrics` endpoint
- Update dashboard to display metrics
- Add cron entry to container entrypoint

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)

## Priority
Medium

## Labels
`enhancement`, `logging`, `monitoring`, `metrics`, `phase-4`
