# typed: strict
# frozen_string_literal: true

class SwitchMode
  extend T::Sig

  VALID_MODES = T.let(%w[fast stealth ghost].freeze, T::Array[String])
  SCRIPTS_PATH = T.let("/opt/lokiguard/scripts", String)
  CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { params(mode: T.nilable(String), sni: T.nilable(String)).returns(ResultType) }
  def self.call(mode:, sni: nil)
    return Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "mode_required", detail: "Mode is required")]) if mode.nil?
    return Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "invalid_mode", detail: "Invalid mode")]) unless VALID_MODES.include?(mode)

    MobileRouterApi.config.logger.info("Switching VPN mode to: #{mode}")

    # Save current mode immediately
    File.write(CURRENT_MODE_FILE, mode)

    # Execute the mode switch script ASYNCHRONOUSLY to avoid blocking the API
    # The script can take 30-60 seconds due to WireGuard retries
    # Pass SNI selection to the script via env var (Ghost mode only)
    env = {}
    env["VLESS_REALITY_SNI"] = sni if mode == "ghost" && sni && !sni.empty?

    pid = Process.spawn(env, "#{SCRIPTS_PATH}/switch-mode.sh", mode,
      out: "/var/log/lokiguard/switch-mode.log",
      err: "/var/log/lokiguard/switch-mode.log"
    )
    Process.detach(pid)

    MobileRouterApi.config.logger.info("Mode switch initiated (pid: #{pid})")
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(result: { mode: mode, status: "switching" })
  rescue StandardError => e
    MobileRouterApi.config.logger.error("Mode switch error: #{e.message}")
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "switch_failed", detail: "Mode switch failed: #{e.message}")])
  end
end
