# typed: strict
# frozen_string_literal: true

class Status
  extend T::Sig

  LEASES_FILE = T.let("/var/run/lokiguard/dnsmasq.leases", String)
  STATUS_FILE = T.let("/var/run/lokiguard/status", String)
  CURRENT_NODE_FILE = T.let("/var/run/lokiguard/current-node", String)
  CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

  # Cache expensive lookups to avoid blocking Puma threads.
  # Public IP changes rarely; system info is fine with 30s staleness.
  PUBLIC_IP_TTL = T.let(900, Integer)  # 15 minutes
  SYSTEM_INFO_TTL = T.let(10, Integer) # seconds

  @public_ip_cache = T.let(nil, T.nilable(String))
  @public_ip_fetched_at = T.let(0.0, Float)
  @system_info_cache = T.let(nil, T.nilable(T::Hash[Symbol, T.nilable(String)]))
  @system_info_fetched_at = T.let(0.0, Float)

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { returns(ResultType) }
  def self.call
    vpn_mode = read_current_mode
    connected = vpn_connected?
    portal_required = captive_portal_detected?
    wifi = WifiNetwork.current

    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(result: {
        vpn_mode: vpn_mode,
        connected: connected,
        status: determine_status(connected, portal_required),
        portal_required: portal_required,
        exit_node: read_exit_node,
        public_ip: cached_public_ip,
        local_ip: fetch_local_ip,
        device_count: count_devices,
        devices: list_devices,
        uptime_seconds: read_uptime,
        system_info: cached_system_info,
        wifi_ap: check_wifi_ap_status,
        current_wifi: wifi&.serialize,
      })
  end

  # ── Cached wrappers ─────────────────────────────────────────────────────────

  sig { returns(T.nilable(String)) }
  private_class_method def self.cached_public_ip
    now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    if @public_ip_cache.nil? || (now - @public_ip_fetched_at) > PUBLIC_IP_TTL
      result = fetch_public_ip
      # Only cache successful lookups — nil means "try again next poll"
      unless result.nil?
        @public_ip_cache = result
        @public_ip_fetched_at = now
      end
    end
    @public_ip_cache
  end

  sig { returns(T::Hash[Symbol, T.nilable(String)]) }
  private_class_method def self.cached_system_info
    now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    if @system_info_cache.nil? || (now - @system_info_fetched_at) > SYSTEM_INFO_TTL
      @system_info_cache = read_system_info
      @system_info_fetched_at = now
    end
    @system_info_cache || { temp: nil, mem: nil, load: nil, cpu: nil, throttled: nil }
  end

  # ── Fast lookups (file reads, no subprocess/network) ─────────────────────────

  sig { returns(T.nilable(String)) }
  private_class_method def self.fetch_local_ip
    output = `ip -4 addr show wlan0 2>/dev/null`
    match = output.match(/inet\s+(\d+\.\d+\.\d+\.\d+)/)
    match ? match[1] : nil
  rescue StandardError
    nil
  end

  sig { returns(String) }
  private_class_method def self.check_wifi_ap_status
    status = system("pgrep hostapd > /dev/null 2>&1")
    status ? "up" : "down"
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
    wg_output = `wg show wg0 2>/dev/null`
    return true if wg_output.include?("latest handshake")

    !!system("pgrep v2ray > /dev/null 2>&1")
  end

  sig { returns(T::Boolean) }
  def self.captive_portal_detected?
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

  # ── Expensive lookups (cached above) ─────────────────────────────────────────

  sig { returns(T.nilable(String)) }
  private_class_method def self.fetch_public_ip
    mode = File.read(CURRENT_MODE_FILE).strip rescue "off"

    # Reduced timeout from 5s to 3s to free Puma threads faster
    ip = if mode == "stealth"
           `curl -s --max-time 3 --socks5-hostname 127.0.0.1:10808 https://api.ipify.org 2>/dev/null`.strip
         else
           `curl -s --max-time 3 https://api.ipify.org 2>/dev/null`.strip
         end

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
  private_class_method def self.read_system_info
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

    cpu = read_cpu_usage
    throttled = read_throttle_status

    { temp: temp, mem: mem, load: load_avg, cpu: cpu, throttled: throttled }
  rescue StandardError
    { temp: nil, mem: nil, load: nil, cpu: nil, throttled: nil }
  end

  sig { returns(T.nilable(String)) }
  private_class_method def self.read_cpu_usage
    return nil unless File.exist?("/proc/stat")

    stat1 = File.readlines("/proc/stat").first
    return nil unless stat1

    parts1 = stat1.split[1..]&.map(&:to_i)
    return nil if parts1.nil? || parts1.empty?

    idle1 = parts1.fetch(3, 0) + parts1.fetch(4, 0)
    total1 = parts1.sum

    sleep(0.1)

    stat2 = File.readlines("/proc/stat").first
    return nil unless stat2

    parts2 = stat2.split[1..]&.map(&:to_i)
    idle2 = (parts2&.fetch(3, 0) || 0) + (parts2&.fetch(4, 0) || 0)
    total2 = parts2&.sum || 0

    idle_delta = idle2 - idle1
    total_delta = total2 - total1

    return "0%" if total_delta == 0

    usage = ((1.0 - idle_delta.to_f / total_delta) * 100).round
    "#{usage}%"
  rescue StandardError
    nil
  end

  sig { returns(T.nilable(String)) }
  private_class_method def self.read_throttle_status
    output = `vcgencmd get_throttled 2>/dev/null`.strip
    return nil if output.empty?

    match = output.match(/throttled=(0x[0-9a-fA-F]+)/)
    return "OK" unless match

    hex_value = match[1].to_s.to_i(16)
    return "OK" if hex_value == 0

    issues = []
    issues << "Under-voltage" if (hex_value & 0x1) != 0
    issues << "Freq-capped" if (hex_value & 0x2) != 0
    issues << "Throttled" if (hex_value & 0x4) != 0
    issues << "Temp-limit" if (hex_value & 0x8) != 0

    issues.empty? ? "OK" : issues.join(", ")
  rescue StandardError
    nil
  end
end
