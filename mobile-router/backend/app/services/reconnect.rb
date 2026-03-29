# typed: strict
# frozen_string_literal: true

class Reconnect
  extend T::Sig

  SCRIPTS_PATH = T.let("/opt/lokiguard/scripts", String)
  CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { returns(ResultType) }
  def self.call
    MobileRouterApi.config.logger.info("Manual reconnect triggered")

    # Read current mode
    current_mode = if File.exist?(CURRENT_MODE_FILE)
                     File.read(CURRENT_MODE_FILE).strip
                   else
                     ENV.fetch("DEFAULT_MODE", "stealth")
                   end

    # Execute reconnect ASYNCHRONOUSLY to avoid blocking the API
    pid = Process.spawn("#{SCRIPTS_PATH}/switch-mode.sh", current_mode,
      out: "/var/log/lokiguard/switch-mode.log",
      err: "/var/log/lokiguard/switch-mode.log"
    )
    Process.detach(pid)

    MobileRouterApi.config.logger.info("Reconnect initiated for mode: #{current_mode} (pid: #{pid})")
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(result: { status: "reconnecting", mode: current_mode })
  rescue StandardError => e
    MobileRouterApi.config.logger.error("Reconnect error: #{e.message}")
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "reconnect_failed", detail: "Reconnect failed: #{e.message}")])
  end
end
