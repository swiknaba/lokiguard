# typed: strict
# frozen_string_literal: true

class Status
  extend T::Sig

  LEASES_FILE = T.let("/var/run/lokiguard/dnsmasq.leases", String)
  STATUS_FILE = T.let("/var/run/lokiguard/status", String)
  CURRENT_NODE_FILE = T.let("/var/run/lokiguard/current-node", String)
  CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { returns(ResultType) }
  def self.call
    vpn_mode = read_current_mode
    connected = vpn_connected?
    portal_required = captive_portal_detected?

    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(result: {
        vpn_mode: vpn_mode,
        connected: connected,
        status: determine_status(connected, portal_required),
        portal_required: portal_required,
        exit_node: read_exit_node,
        public_ip: fetch_public_ip,
        device_count: count_devices,
        devices: list_devices,
        uptime_seconds: read_uptime,
        system_info: read_system_info,
      })
  end

  sig { returns(T.nilable(String)) }
  def self.read_current_mode
    return nil unless File.exist?(CURRENT_MODE_FILE)

    File.read(CURRENT_MODE_FILE).strip
  rescue StandardError
    nil
  end

  sig { returns(T::Boolean) }
  def self.vpn_connected?
    # Check if WireGuard or V2Ray interface is up and has a handshake
    !!(system("wg show wg0 2>/dev/null | grep -q 'latest handshake'") ||
      system("pgrep v2ray > /dev/null 2>&1"))
  end

  sig { returns(T::Boolean) }
  def self.captive_portal_detected?
    # Check for portal mode flag
    File.exist?("/var/run/lokiguard/portal-mode")
  end

  sig { params(connected: T::Boolean, portal: T::Boolean).returns(String) }
  def self.determine_status(connected, portal)
    return "portal_required" if portal
    return "connected" if connected

    "disconnected"
  end

  sig { returns(T.nilable(T::Hash[String, String])) }
  def self.read_exit_node
    return nil unless File.exist?(CURRENT_NODE_FILE)

    node_name = File.read(CURRENT_NODE_FILE).strip
    { "name" => node_name }
  rescue StandardError
    nil
  end

  sig { returns(T.nilable(String)) }
  def self.fetch_public_ip
    # Try to get public IP through the VPN
    ip = `curl -s --max-time 5 https://api.ipify.org 2>/dev/null`.strip
    ip.empty? ? nil : ip
  rescue StandardError
    nil
  end

  sig { returns(Integer) }
  def self.count_devices
    list_devices.length
  end

  sig { returns(T::Array[T::Hash[String, String]]) }
  def self.list_devices
    return [] unless File.exist?(LEASES_FILE)

    devices = []
    File.readlines(LEASES_FILE).each do |line|
      parts = line.strip.split(/\s+/)
      next if parts.length < 4

      devices << {
        "mac" => parts[1],
        "ip" => parts[2],
        "hostname" => parts[3] == "*" ? nil : parts[3],
      }.compact
    end
    devices
  rescue StandardError
    []
  end

  sig { returns(T.nilable(Integer)) }
  def self.read_uptime
    return nil unless File.exist?("/proc/uptime")

    File.read("/proc/uptime").split.first.to_i
  rescue StandardError
    nil
  end

  sig { returns(T::Hash[Symbol, T.nilable(String)]) }
  def self.read_system_info
    temp = nil
    if File.exist?("/sys/class/thermal/thermal_zone0/temp")
      temp_raw = File.read("/sys/class/thermal/thermal_zone0/temp").strip.to_i
      temp = "#{temp_raw / 1000}C"
    end

    mem = nil
    if File.exist?("/proc/meminfo")
      meminfo = File.read("/proc/meminfo")
      total_match = meminfo.match(/MemTotal:\s+(\d+)/)
      free_match = meminfo.match(/MemAvailable:\s+(\d+)/)

      if total_match && free_match
        total = total_match[1].to_i
        free = free_match[1].to_i
        if total > 0
          used = total - free
          percent = (used.to_f / total * 100).round
          mem = "#{percent}%"
        end
      end
    end

    load_avg = nil
    if File.exist?("/proc/loadavg")
      load_avg = File.read("/proc/loadavg").split.first
    end

    { temp: temp, mem: mem, load: load_avg }
  rescue StandardError
    { temp: nil, mem: nil, load: nil }
  end
end
