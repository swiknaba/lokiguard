# typed: strict
# frozen_string_literal: true

module Services
  class SwitchMode
    extend T::Sig

    VALID_MODES = T.let(%w[fast stealth].freeze, T::Array[String])
    SCRIPTS_PATH = T.let("/opt/lokiguard/scripts", String)
    CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

    sig { params(mode: T.nilable(String)).returns(Kirei::Services::Result) }
    def self.call(mode:)
      return Kirei::Services::Result.failure(error: "Mode is required") if mode.nil?
      return Kirei::Services::Result.failure(error: "Invalid mode") unless VALID_MODES.include?(mode)

      MobileRouterApi.config.logger.info("Switching VPN mode to: #{mode}")

      # Execute the mode switch script
      success = system("#{SCRIPTS_PATH}/switch-mode.sh", mode)

      if success
        # Save current mode
        File.write(CURRENT_MODE_FILE, mode)

        MobileRouterApi.config.logger.info("Mode switched successfully to: #{mode}")
        Kirei::Services::Result.success(data: { mode: mode, status: "switching" })
      else
        MobileRouterApi.config.logger.error("Failed to switch mode to: #{mode}")
        Kirei::Services::Result.failure(error: "Failed to switch mode")
      end
    rescue StandardError => e
      MobileRouterApi.config.logger.error("Mode switch error: #{e.message}")
      Kirei::Services::Result.failure(error: "Mode switch failed: #{e.message}")
    end
  end
end
