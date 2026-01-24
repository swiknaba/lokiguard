# typed: strict
# frozen_string_literal: true

module Controllers
  class Api < Base
    extend T::Sig

    # GET /api/status - Current VPN and connection status
    sig { returns(T.anything) }
    def status
      result = Status.call

      render(Oj.dump(result.result, mode: :compat), status: 200)
    end

    # POST /api/mode - Switch VPN mode (fast/stealth)
    sig { returns(T.anything) }
    def switch_mode
      mode = params.fetch("mode", nil)

      result = SwitchMode.call(mode: mode)

      if result.success?
        render(Oj.dump(result.result, mode: :compat), status: 200)
      else
        render(Oj.dump({ errors: result.errors.map { |e| { code: e.code, detail: e.detail } } }, mode: :compat), status: 400)
      end
    end

    # POST /api/reconnect - Trigger VPN reconnection
    sig { returns(T.anything) }
    def reconnect
      result = Reconnect.call

      if result.success?
        render(Oj.dump(result.result, mode: :compat), status: 200)
      else
        render(Oj.dump({ errors: result.errors.map { |e| { code: e.code, detail: e.detail } } }, mode: :compat), status: 500)
      end
    end

    # POST /api/portal/verify - Verify captive portal login completed
    sig { returns(T.anything) }
    def verify_portal
      result = CaptivePortal.verify

      if result.success?
        render(Oj.dump(result.result, mode: :compat), status: 200)
      else
        render(Oj.dump({ errors: result.errors.map { |e| { code: e.code, detail: e.detail } } }, mode: :compat), status: 503)
      end
    end

    # POST /api/wifi/restart - Restart WiFi AP and DHCP
    sig { returns(T.anything) }
    def restart_wifi
      result = RestartWifi.call

      if result.success?
        render(Oj.dump(result.result, mode: :compat), status: 200)
      else
        render(Oj.dump({ errors: result.errors.map { |e| { code: e.code, detail: e.detail } } }, mode: :compat), status: 500)
      end
    end
  end
end
