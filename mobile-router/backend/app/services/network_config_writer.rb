# typed: strict
# frozen_string_literal: true

# Reads all WifiNetwork rows from the DB and patches the netplan YAML config
# file, replacing only the `access-points` and `regulatory-domain` keys under
# `wifis -> wlan0`. All other config in the file is preserved.
class NetworkConfigWriter
  extend T::Sig

  CONFIG_PATH = T.let(ENV.fetch("NETWORK_CONFIG_PATH", "/boot/firmware/network-config"), String)

  sig { returns(Kirei::Services::Result[T::Hash[String, T.untyped]]) }
  def self.call
    networks = WifiNetwork.all

    # Build the access-points hash: { "SSID" => { "password" => "..." } }
    access_points = {}
    reg_domains = T.let([], T::Array[String])

    networks.each do |net|
      entry = {}
      entry["password"] = net.password if net.password
      access_points[net.ssid] = entry
      reg_domains << net.regulatory_domain
    end

    # Use the most frequently seen regulatory domain, fallback to "DE"
    chosen_domain = reg_domains.tally.max_by { |_domain, count| count }&.first || "DE"

    # Read existing config to preserve everything we don't manage
    config = if File.exist?(CONFIG_PATH)
               T.let(YAML.safe_load(File.read(CONFIG_PATH)), T.nilable(T::Hash[String, T.untyped])) || {}
             else
               {}
             end

    # Ensure the nested structure exists
    config["network"] ||= {}
    config["network"]["version"] ||= 2
    config["network"]["wifis"] ||= {}
    config["network"]["wifis"]["wlan0"] ||= { "dhcp4" => true, "optional" => true }

    # Patch only the keys we own
    config["network"]["wifis"]["wlan0"]["access-points"] = access_points
    config["network"]["wifis"]["wlan0"]["regulatory-domain"] = chosen_domain

    yaml_content = YAML.dump(config)

    # Atomic write: write to temp file, then rename
    tmp_path = "#{CONFIG_PATH}.tmp"
    File.write(tmp_path, yaml_content)
    File.rename(tmp_path, CONFIG_PATH)

    MobileRouterApi.config.logger.info("Network config written to #{CONFIG_PATH} with #{networks.size} networks")

    Kirei::Services::Result[T::Hash[String, T.untyped]].new(
      result: { "status" => "written", "network_count" => networks.size }
    )
  rescue StandardError => e
    MobileRouterApi.config.logger.error("Failed to write network config: #{e.message}")
    Kirei::Services::Result[T::Hash[String, T.untyped]].new(
      errors: [Kirei::Errors::JsonApiError.new(code: "config_write_failed", detail: e.message)]
    )
  end
end
