# typed: strict
# frozen_string_literal: true

module Services
  class Reconnect
    extend T::Sig

    SCRIPTS_PATH = T.let("/opt/lokiguard/scripts", String)
    CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

    sig { returns(Kirei::Services::Result) }
    def self.call
      MobileRouterApi.config.logger.info("Manual reconnect triggered")

      # Read current mode
      current_mode = if File.exist?(CURRENT_MODE_FILE)
                       File.read(CURRENT_MODE_FILE).strip
                     else
                       ENV.fetch("DEFAULT_MODE", "fast")
                     end

      # Execute reconnect by re-running the mode switch
      success = system("#{SCRIPTS_PATH}/switch-mode.sh", current_mode)

      if success
        MobileRouterApi.config.logger.info("Reconnect initiated for mode: #{current_mode}")
        Kirei::Services::Result.success(data: { status: "reconnecting", mode: current_mode })
      else
        MobileRouterApi.config.logger.error("Reconnect failed")
        Kirei::Services::Result.failure(error: "Reconnect failed")
      end
    rescue StandardError => e
      MobileRouterApi.config.logger.error("Reconnect error: #{e.message}")
      Kirei::Services::Result.failure(error: "Reconnect failed: #{e.message}")
    end
  end
end
