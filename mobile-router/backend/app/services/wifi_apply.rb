# typed: strict
# frozen_string_literal: true

# Regenerates the network-config file from DB and triggers the host
# to pick up the new WiFi credentials without a full device reboot.
#
# The container is privileged with host networking, which allows us to
# signal host processes. We use `nsenter` to run commands in the host's
# PID namespace when needed.
class WifiApply
  extend T::Sig

  sig { returns(Kirei::Services::Result[T::Hash[String, T.untyped]]) }
  def self.call
    # Step 1: Regenerate the netplan config file from DB (persists across reboots)
    write_result = NetworkConfigWriter.call
    return write_result unless write_result.success?

    # Step 2: Trigger WiFi reconfiguration on the host
    # The container runs with --privileged and network_mode: host.
    # We use nsenter to execute nmcli in the host's PID/mount namespace,
    # which lets us control NetworkManager even from inside the container.
    log_file = "/var/log/lokiguard/wifi-apply.log"
    pid = Process.spawn(
      "nsenter", "-t", "1", "-m", "-u", "-i", "-n", "-p", "--",
      "nmcli", "connection", "reload",
      out: log_file,
      err: log_file
    )
    Process.detach(pid)

    MobileRouterApi.config.logger.info("WiFi apply triggered via nsenter + nmcli reload")

    Kirei::Services::Result[T::Hash[String, T.untyped]].new(
      result: { "status" => "applying", "message" => "Network config updated, WiFi reconfiguring" }
    )
  rescue StandardError => e
    MobileRouterApi.config.logger.error("WiFi apply error: #{e.message}")
    Kirei::Services::Result[T::Hash[String, T.untyped]].new(
      errors: [Kirei::Errors::JsonApiError.new(code: "wifi_apply_failed", detail: e.message)]
    )
  end
end
