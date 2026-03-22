# typed: strict
# frozen_string_literal: true

module Controllers
  class Api < Base
    # GET /api/status - Current VPN and connection status
    sig { returns(T.anything) }
    def status
      result = Status.call
      render_result(result)
    end

    # POST /api/mode - Switch VPN mode (fast/stealth)
    sig { returns(T.anything) }
    def switch_mode
      mode = params.fetch("mode", nil)
      result = SwitchMode.call(mode: mode)
      render_result(result)
    end

    # POST /api/reconnect - Trigger VPN reconnection
    sig { returns(T.anything) }
    def reconnect
      result = Reconnect.call
      render_result(result, status_failure: 500)
    end

    # POST /api/portal/verify - Verify captive portal login completed
    sig { returns(T.anything) }
    def verify_portal
      result = CaptivePortal.verify
      render_result(result, status_failure: 503)
    end

    # POST /api/wifi/restart - Restart WiFi AP and DHCP
    sig { returns(T.anything) }
    def restart_wifi
      result = RestartWifi.call
      render_result(result, status_failure: 500)
    end

    # POST /api/speedtest - Run network diagnostics
    sig { returns(T.anything) }
    def run_speedtest
      type = params.fetch("type", "all")
      result = Speedtest.call(type: type)
      render_result(result, status_failure: 409, status_success: 202)
    end

    # GET /api/speedtest - Get cached speed test results
    sig { returns(T.anything) }
    def speedtest_results
      render_json(Speedtest.results, status: 200)
    end
  end
end
