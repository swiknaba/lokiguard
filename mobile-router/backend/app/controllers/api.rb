# typed: strict
# frozen_string_literal: true

module Controllers
  class Api < Base
    extend T::Sig

    # GET /api/status - Current VPN and connection status
    sig { returns(T.anything) }
    def status
      result = Services::Status.call

      render(Oj.dump(result.data, mode: :compat), status: 200)
    end

    # POST /api/mode - Switch VPN mode (fast/stealth)
    sig { returns(T.anything) }
    def switch_mode
      mode = params.fetch("mode", nil)

      result = Services::SwitchMode.call(mode: mode)

      if result.success?
        render(Oj.dump(result.data, mode: :compat), status: 200)
      else
        render(Oj.dump({ error: result.error }, mode: :compat), status: 400)
      end
    end

    # POST /api/reconnect - Trigger VPN reconnection
    sig { returns(T.anything) }
    def reconnect
      result = Services::Reconnect.call

      if result.success?
        render(Oj.dump(result.data, mode: :compat), status: 200)
      else
        render(Oj.dump({ error: result.error }, mode: :compat), status: 500)
      end
    end

    # POST /api/portal/verify - Verify captive portal login completed
    sig { returns(T.anything) }
    def verify_portal
      result = Services::CaptivePortal.verify

      if result.success?
        render(Oj.dump(result.data, mode: :compat), status: 200)
      else
        render(Oj.dump({ error: result.error }, mode: :compat), status: 503)
      end
    end
  end
end
