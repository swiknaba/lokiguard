# typed: strict
# frozen_string_literal: true

module Controllers
  class Health < Base
    sig { returns(T.anything) }
    def livez
      render(MobileRouterApi.version, status: 200)
    end

    sig { returns(T.anything) }
    def healthz
      render(MobileRouterApi.version, status: 204)
    end
  end
end
