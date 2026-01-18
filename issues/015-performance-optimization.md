# Performance Optimization and Hardware Support

## Description
Optimize LokiGuard for Raspberry Pi and optionally add LED status indicator.

## Acceptance Criteria
- [ ] Apply basic Raspberry Pi performance tuning
- [ ] Set container resource limits
- [ ] Optional: Single LED for connection status

## Performance Tuning

### Raspberry Pi Optimizations
```bash
#!/bin/bash
# performance-tuning.sh

# Reduce GPU memory (headless)
echo "gpu_mem=16" >> /boot/config.txt

# Network buffer tuning
echo "net.core.rmem_max=262144" >> /etc/sysctl.conf
echo "net.core.wmem_max=262144" >> /etc/sysctl.conf

# Disable swap (SD card preservation)
swapoff -a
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
```

## LED Status Indicator (Optional)

### Single LED (GPIO 18)
- **Solid green**: VPN connected
- **Blinking**: Connecting or reconnecting
- **Off**: Disconnected or error

### Simple Implementation
```bash
#!/bin/bash
# led-status.sh

LED_PIN=18

led_on() {
  echo "1" > /sys/class/gpio/gpio$LED_PIN/value
}

led_off() {
  echo "0" > /sys/class/gpio/gpio$LED_PIN/value
}

led_blink() {
  while true; do
    led_on; sleep 0.5
    led_off; sleep 0.5
  done
}

# Usage based on VPN status
case "$1" in
  connected) led_on ;;
  connecting) led_blink ;;
  disconnected) led_off ;;
esac
```

## Files to Create
- `mobile-router/scripts/performance-tuning.sh`
- `mobile-router/scripts/led-status.sh` (optional)

## Future Enhancements (Not v1)
- OLED display
- Multiple LEDs
- Temperature monitoring
- CPU governor switching

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)

## Priority
Low

## Labels
`enhancement`, `performance`, `hardware`, `raspberry-pi`, `phase-4`
