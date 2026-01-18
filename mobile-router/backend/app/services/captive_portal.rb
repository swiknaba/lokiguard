# typed: strict
# frozen_string_literal: true

module Services
  class CaptivePortal
    extend T::Sig

    SCRIPTS_PATH = T.let("/opt/lokiguard/scripts", String)
    PORTAL_MODE_FILE = T.let("/var/run/lokiguard/portal-mode", String)

    # Detect if captive portal is present on upstream network
    sig { returns(Kirei::Services::Result) }
    def self.detect
      result = `#{SCRIPTS_PATH}/detect-captive-portal.sh 2>/dev/null`.strip

      case result
      when "CONNECTED"
        Kirei::Services::Result.success(data: { status: "connected", portal_required: false })
      when "CAPTIVE_PORTAL"
        enable_portal_mode
        Kirei::Services::Result.success(data: { status: "portal_required", portal_required: true })
      else
        Kirei::Services::Result.success(data: { status: "no_internet", portal_required: false })
      end
    rescue StandardError => e
      MobileRouterApi.config.logger.error("Portal detection error: #{e.message}")
      Kirei::Services::Result.failure(error: "Detection failed")
    end

    # Verify that captive portal login was completed
    sig { returns(Kirei::Services::Result) }
    def self.verify
      MobileRouterApi.config.logger.info("Verifying captive portal login")

      # Check if internet now works
      result = `#{SCRIPTS_PATH}/detect-captive-portal.sh 2>/dev/null`.strip

      if result == "CONNECTED"
        disable_portal_mode
        MobileRouterApi.config.logger.info("Captive portal completed, enabling VPN")
        Kirei::Services::Result.success(data: { status: "vpn_enabled" })
      else
        MobileRouterApi.config.logger.warn("Internet still not available after portal login")
        Kirei::Services::Result.failure(error: "Internet still not available")
      end
    rescue StandardError => e
      MobileRouterApi.config.logger.error("Portal verification error: #{e.message}")
      Kirei::Services::Result.failure(error: "Verification failed")
    end

    sig { void }
    def self.enable_portal_mode
      system("#{SCRIPTS_PATH}/enable-portal-mode.sh")
      File.write(PORTAL_MODE_FILE, Time.now.to_i.to_s)
      MobileRouterApi.config.logger.info("Portal mode enabled")
    end

    sig { void }
    def self.disable_portal_mode
      # Re-enable VPN with current mode
      current_mode = ENV.fetch("DEFAULT_MODE", "fast")
      system("#{SCRIPTS_PATH}/switch-mode.sh", current_mode)
      File.delete(PORTAL_MODE_FILE) if File.exist?(PORTAL_MODE_FILE)
      MobileRouterApi.config.logger.info("Portal mode disabled, VPN enabled")
    end
  end
end
