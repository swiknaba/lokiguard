# typed: strict
# frozen_string_literal: true

class SwitchMode
  extend T::Sig

  VALID_MODES = T.let(%w[fast stealth].freeze, T::Array[String])
  SCRIPTS_PATH = T.let("/opt/lokiguard/scripts", String)
  CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { params(mode: T.nilable(String)).returns(ResultType) }
  def self.call(mode:)
    return Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "mode_required", detail: "Mode is required")]) if mode.nil?
    return Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "invalid_mode", detail: "Invalid mode")]) unless VALID_MODES.include?(mode)

    MobileRouterApi.config.logger.info("Switching VPN mode to: #{mode}")

    # Execute the mode switch script
    success = system("#{SCRIPTS_PATH}/switch-mode.sh", mode)

    if success
      # Save current mode
      File.write(CURRENT_MODE_FILE, mode)

      MobileRouterApi.config.logger.info("Mode switched successfully to: #{mode}")
      Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(result: { mode: mode, status: "switching" })
    else
      MobileRouterApi.config.logger.error("Failed to switch mode to: #{mode}")
      Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "switch_failed", detail: "Failed to switch mode")])
    end
  rescue StandardError => e
    MobileRouterApi.config.logger.error("Mode switch error: #{e.message}")
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [Kirei::Errors::JsonApiError.new(code: "switch_failed", detail: "Mode switch failed: #{e.message}")])
  end
end
