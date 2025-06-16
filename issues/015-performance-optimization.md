# Performance Optimization and Hardware Support

## Description
Implement performance optimizations for Raspberry Pi hardware and add support for optional LED/OLED status indicators to enhance user experience and system efficiency.

## Acceptance Criteria
- [ ] Optimize system performance for Raspberry Pi hardware
- [ ] Implement CPU and memory usage optimizations
- [ ] Add support for LED status indicators
- [ ] Implement OLED display for system status
- [ ] Optimize network performance and throughput
- [ ] Add hardware-specific optimizations
- [ ] Implement power management features
- [ ] Create performance monitoring and tuning

## Technical Requirements

### System Optimizations
- CPU governor settings for performance vs power saving
- Memory optimization and garbage collection tuning
- Disk I/O optimization for SD cards
- Network buffer tuning for VPN performance
- Container resource limits and allocation
- System service optimization

### Hardware Support
- GPIO control for LED indicators
- I2C/SPI support for OLED displays
- Hardware-specific performance tuning
- Temperature monitoring and thermal throttling
- Power consumption optimization
- USB WiFi adapter optimization

## Implementation Details

### LED Status Indicators
```ruby
# typed: strict
# frozen_string_literal: true

class LedIndicatorService
  extend T::Sig

  LED_PINS = {
    power: 18,      # Green LED - Power/System status
    vpn: 19,        # Blue LED - VPN connection status
    activity: 20,   # Red LED - Network activity
    error: 21       # Yellow LED - Error status
  }.freeze

  sig { params(led: Symbol, state: String).returns(Kirei::Services::Result) }
  def self.call(led:, state:)
    return Kirei::Services::Result.failure(error: "Invalid LED") unless LED_PINS.key?(led)

    pin = LED_PINS[led]

    case state
    when "on"
      set_gpio_high(pin)
    when "off"
      set_gpio_low(pin)
    when "blink"
      start_blink(pin)
    when "pulse"
      start_pulse(pin)
    else
      return Kirei::Services::Result.failure(error: "Invalid state")
    end

    Kirei::Services::Result.success(data: { led: led, state: state })
  end

  private

  sig { params(pin: Integer).void }
  def self.set_gpio_high(pin)
    # Set GPIO pin high
    system("echo '1' > /sys/class/gpio/gpio#{pin}/value")
  end

  sig { params(pin: Integer).void }
  def self.set_gpio_low(pin)
    # Set GPIO pin low
    system("echo '0' > /sys/class/gpio/gpio#{pin}/value")
  end

  sig { params(pin: Integer).void }
  def self.start_blink(pin)
    # Start blinking pattern
    Thread.new do
      loop do
        set_gpio_high(pin)
        sleep(0.5)
        set_gpio_low(pin)
        sleep(0.5)
      end
    end
  end
end
```

### OLED Display Support
```ruby
# typed: strict
# frozen_string_literal: true

class OledDisplayService
  extend T::Sig

  DISPLAY_WIDTH = 128
  DISPLAY_HEIGHT = 64

  sig { params(lines: T::Array[String]).returns(Kirei::Services::Result) }
  def self.call(lines:)
    # Update OLED display with status information

    display_data = format_display_data(lines)
    write_to_display(display_data)

    Kirei::Services::Result.success(data: { lines: lines })
  end

  sig { returns(Kirei::Services::Result) }
  def self.show_status
    # Display current system status

    status_lines = [
      "LokiGuard Router",
      get_vpn_status,
      get_connection_info,
      get_system_stats
    ]

    call(lines: status_lines)
  end

  private

  sig { params(lines: T::Array[String]).returns(String) }
  def self.format_display_data(lines)
    # Format text for OLED display
    # Handle font sizes and positioning
  end

  sig { params(data: String).void }
  def self.write_to_display(data)
    # Write to I2C/SPI display
    # Handle display driver communication
  end

  sig { returns(String) }
  def self.get_vpn_status
    # Get current VPN status for display
    "VPN: Connected (Fast)"
  end

  sig { returns(String) }
  def self.get_connection_info
    # Get connection information
    "IP: 192.168.4.1"
  end

  sig { returns(String) }
  def self.get_system_stats
    # Get system statistics
    "CPU: 45% RAM: 512MB"
  end
end
```

### Performance Tuning Script
```bash
#!/bin/bash
# performance-tuning.sh - Optimize Raspberry Pi performance

# CPU Governor Settings
echo "performance" > /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor

# Memory optimizations
echo 1 > /proc/sys/vm/overcommit_memory
echo 50 > /proc/sys/vm/swappiness
echo 1000 > /proc/sys/vm/dirty_expire_centisecs
echo 1500 > /proc/sys/vm/dirty_writeback_centisecs

# Network optimizations
echo 262144 > /proc/sys/net/core/rmem_max
echo 262144 > /proc/sys/net/core/wmem_max
echo 1 > /proc/sys/net/ipv4/tcp_window_scaling
echo 1 > /proc/sys/net/ipv4/tcp_timestamps
echo 1 > /proc/sys/net/ipv4/tcp_sack

# Disk I/O optimizations for SD card
echo noop > /sys/block/mmcblk0/queue/scheduler
echo 1024 > /sys/block/mmcblk0/queue/read_ahead_kb

# GPU memory split (minimal for headless)
echo "gpu_mem=16" >> /boot/config.txt

echo "Performance tuning applied"
```

### System Monitoring
```ruby
# typed: strict
# frozen_string_literal: true

class PerformanceMonitoringService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Monitor system performance metrics

    metrics = {
      cpu_usage: get_cpu_usage,
      memory_usage: get_memory_usage,
      temperature: get_temperature,
      disk_io: get_disk_io,
      network_throughput: get_network_throughput
    }

    # Update LED indicators based on performance
    update_status_indicators(metrics)

    # Update OLED display if available
    update_display(metrics) if oled_available?

    Kirei::Services::Result.success(data: metrics)
  end

  private

  sig { returns(Float) }
  def self.get_cpu_usage
    # Get CPU usage percentage
    `top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1`.to_f
  end

  sig { returns(Float) }
  def self.get_memory_usage
    # Get memory usage percentage
    `free | grep Mem | awk '{printf "%.1f", $3/$2 * 100.0}'`.to_f
  end

  sig { returns(Float) }
  def self.get_temperature
    # Get CPU temperature
    `vcgencmd measure_temp | cut -d'=' -f2 | cut -d"'" -f1`.to_f
  end

  sig { params(metrics: T::Hash[Symbol, Float]).void }
  def self.update_status_indicators(metrics)
    # Update LED indicators based on system status

    if metrics[:cpu_usage] > 80
      LedIndicatorService.call(led: :error, state: "on")
    elsif metrics[:temperature] > 70
      LedIndicatorService.call(led: :error, state: "blink")
    else
      LedIndicatorService.call(led: :power, state: "on")
    end
  end

  sig { params(metrics: T::Hash[Symbol, Float]).void }
  def self.update_display(metrics)
    # Update OLED display with performance metrics

    lines = [
      "System Status",
      "CPU: #{metrics[:cpu_usage].round(1)}%",
      "RAM: #{metrics[:memory_usage].round(1)}%",
      "Temp: #{metrics[:temperature].round(1)}°C"
    ]

    OledDisplayService.call(lines: lines)
  end

  sig { returns(T::Boolean) }
  def self.oled_available?
    # Check if OLED display is connected
    File.exist?("/dev/i2c-1")
  end
end
```

### Hardware Configuration
```bash
# hardware-setup.sh - Configure hardware interfaces

# Enable GPIO
echo "dtparam=gpio=on" >> /boot/config.txt

# Enable I2C for OLED display
echo "dtparam=i2c_arm=on" >> /boot/config.txt
echo "i2c-dev" >> /etc/modules

# Enable SPI if needed
echo "dtparam=spi=on" >> /boot/config.txt

# Configure GPIO pins for LEDs
for pin in 18 19 20 21; do
    echo $pin > /sys/class/gpio/export
    echo "out" > /sys/class/gpio/gpio$pin/direction
done

# Set up I2C permissions
usermod -a -G i2c pi

echo "Hardware interfaces configured"
```

### Resource Optimization
```yaml
# docker-compose.yml resource limits
version: '3.8'
services:
  lokiguard-router:
    image: lokiguard-router:latest
    container_name: lokiguard-router
    privileged: true
    network_mode: host
    restart: always

    # Resource limits optimized for Raspberry Pi
    deploy:
      resources:
        limits:
          cpus: '0.8'           # Leave 20% CPU for system
          memory: 512M          # Limit memory usage
        reservations:
          cpus: '0.2'           # Reserve minimum CPU
          memory: 256M          # Reserve minimum memory

    # Environment variables for performance
    environment:
      - RUBY_GC_HEAP_INIT_SLOTS=10000
      - RUBY_GC_HEAP_FREE_SLOTS=4000
      - RUBY_GC_HEAP_GROWTH_FACTOR=1.1
      - RUBY_GC_HEAP_GROWTH_MAX_SLOTS=10000
```

### Status Display Updates
```ruby
# typed: strict
# frozen_string_literal: true

class StatusDisplayService
  extend T::Sig

  sig { returns(Kirei::Services::Result) }
  def self.call
    # Update all status displays

    vpn_status = get_vpn_status
    system_status = get_system_status

    # Update LED indicators
    update_leds(vpn_status, system_status)

    # Update OLED display
    update_oled(vpn_status, system_status)

    Kirei::Services::Result.success(data: { vpn: vpn_status, system: system_status })
  end

  private

  sig { params(vpn_status: String, system_status: T::Hash[Symbol, T.untyped]).void }
  def self.update_leds(vpn_status, system_status)
    # Update LED indicators based on status

    case vpn_status
    when "connected"
      LedIndicatorService.call(led: :vpn, state: "on")
    when "connecting"
      LedIndicatorService.call(led: :vpn, state: "blink")
    when "disconnected"
      LedIndicatorService.call(led: :vpn, state: "off")
    end

    # System status LED
    if system_status[:healthy]
      LedIndicatorService.call(led: :power, state: "on")
    else
      LedIndicatorService.call(led: :error, state: "on")
    end
  end

  sig { params(vpn_status: String, system_status: T::Hash[Symbol, T.untyped]).void }
  def self.update_oled(vpn_status, system_status)
    # Update OLED display with current status

    lines = [
      "LokiGuard v1.0",
      "VPN: #{vpn_status.capitalize}",
      "Clients: #{system_status[:clients]}",
      "Uptime: #{system_status[:uptime]}"
    ]

    OledDisplayService.call(lines: lines)
  end
end
```

## Files to Create
- `mobile-router/web-dashboard/services/led_indicator_service.rb`
- `mobile-router/web-dashboard/services/oled_display_service.rb`
- `mobile-router/web-dashboard/services/performance_monitoring_service.rb`
- `mobile-router/web-dashboard/services/status_display_service.rb`
- `mobile-router/scripts/performance-tuning.sh`
- `mobile-router/scripts/hardware-setup.sh`
- `mobile-router/config/hardware.yml`
- `mobile-router/systemd/lokiguard-status.service`

## Dependencies
- Issue #003 (Mobile Router Docker Compose Setup)
- Issue #005 (Mobile Router Web Dashboard)
- Issue #013 (Logging and Monitoring System)

## Priority
Low

## Labels
`enhancement`, `performance`, `hardware`, `raspberry-pi`, `led`, `oled`, `phase-4`
