# typed: strict
# frozen_string_literal: true

module Controllers
  class Api < Base
    sig { returns(T.anything) }
    def status
      result = Status.call
      render_result(result)
    end

    sig { returns(T.anything) }
    def switch_mode
      mode = params.fetch("mode", nil)
      sni = params.fetch("sni", nil)
      result = SwitchMode.call(mode: mode, sni: sni)
      render_result(result)
    end

    sig { returns(T.anything) }
    def reconnect
      result = Reconnect.call
      render_result(result, status_failure: 500)
    end

    sig { returns(T.anything) }
    def verify_portal
      result = CaptivePortal.verify
      render_result(result, status_failure: 503)
    end

    sig { returns(T.anything) }
    def run_speedtest
      type = params.fetch("type", "all")
      result = Speedtest.call(type: type)
      render_result(result, status_failure: 409, status_success: 202)
    end

    sig { returns(T.anything) }
    def speedtest_results
      render_json(Speedtest.results, status: 200)
    end
  end
end
