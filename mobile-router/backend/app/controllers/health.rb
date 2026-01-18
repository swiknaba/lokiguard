# typed: strict
# frozen_string_literal: true

module Controllers
  class Health < Base
    sig { returns(T.anything) }
    def livez
      MobileRouterApi.config.logger.info("Health check")
      MobileRouterApi.config.logger.info(params.inspect)
      render(MobileRouterApi.version, status: 200)
    end
  end
end
