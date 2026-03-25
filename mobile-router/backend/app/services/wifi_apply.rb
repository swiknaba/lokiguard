# typed: strict
# frozen_string_literal: true

# Regenerates the network-config file from DB and triggers wpa_supplicant
# to pick up the new configuration without a full device reboot.
#
# NOTE: We use `wpa_cli reconfigure` to apply WiFi changes without rebooting.
# If this proves unreliable on certain Pi setups, consider switching to a full
# `wpa_supplicant` restart or a device reboot instead.
class WifiApply
  extend T::Sig

  sig { returns(Kirei::Services::Result[T::Hash[String, T.untyped]]) }
  def self.call
    # Step 1: Regenerate the config file from DB
    write_result = NetworkConfigWriter.call
    return write_result unless write_result.success?

    # Step 2: Trigger wpa_supplicant to reload config
    # NOTE: `wpa_cli reconfigure` avoids a full reboot. If this does not
    # reliably connect to new networks, replace with a reboot approach.
    pid = Process.spawn(
      "wpa_cli", "-i", "wlan0", "reconfigure",
      out: "/var/log/lokiguard/wifi-apply.log",
      err: "/var/log/lokiguard/wifi-apply.log"
    )
    Process.detach(pid)

    MobileRouterApi.config.logger.info("WiFi apply triggered (wpa_cli reconfigure, pid: #{pid})")

    Kirei::Services::Result[T::Hash[String, T.untyped]].new(
      result: { "status" => "applying", "message" => "Network config updated and WiFi reconfiguring" }
    )
  rescue StandardError => e
    MobileRouterApi.config.logger.error("WiFi apply error: #{e.message}")
    Kirei::Services::Result[T::Hash[String, T.untyped]].new(
      errors: [Kirei::Errors::JsonApiError.new(code: "wifi_apply_failed", detail: e.message)]
    )
  end
end
