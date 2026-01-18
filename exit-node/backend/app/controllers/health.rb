# typed: strict
# frozen_string_literal: true

module Controllers
  class Health < Base
    sig { returns(T.anything) }
    def livez
      ExitNodeApi.config.logger.info("Health check")
      ExitNodeApi.config.logger.info(params.inspect)
      render(ExitNodeApi.version, status: 200)
    end
  end
end
