# typed: strict
# frozen_string_literal: true

module Controllers
  class Health < Base
    # GET /livez - Kubernetes-style liveness check
    sig { returns(T.anything) }
    def livez
      render(MobileRouterApi.version, status: 200)
    end

    # GET /healthz - Simple health check for Docker
    # Returns 204 No Content to indicate the service is running
    sig { returns(T.anything) }
    def healthz
      render("", status: 204)
    end
  end
end
