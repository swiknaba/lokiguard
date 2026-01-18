# typed: strict
# frozen_string_literal: true

module Services
  class Status
    extend T::Sig

    LEASES_FILE = T.let("/var/run/lokiguard/dnsmasq.leases", String)
    STATUS_FILE = T.let("/var/run/lokiguard/status", String)
    CURRENT_NODE_FILE = T.let("/var/run/lokiguard/current-node", String)
    CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

    sig { returns(Kirei::Services::Result) }
    def self.call
      vpn_mode = read_current_mode
      connected = vpn_connected?
      portal_required = captive_portal_detected?

      Kirei::Services::Result.success(
        data: {
          vpn_mode: vpn_mode,
          connected: connected,
          status: determine_status(connected, portal_required),
          portal_required: portal_required,
          exit_node: read_exit_node,
          public_ip: fetch_public_ip,
          device_count: count_devices,
          devices: list_devices,
          uptime_seconds: read_uptime,
        },
      )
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
      system("wg show wg0 2>/dev/null | grep -q 'latest handshake'") ||
        system("pgrep v2ray > /dev/null 2>&1")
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
      `curl -s --max-time 5 https://api.ipify.org 2>/dev/null`.strip.presence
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
  end
end
