# typed: strict
# frozen_string_literal: true

module Controllers
  class Node < Base
    extend T::Sig

    # GET /public-key - WireGuard public key for mobile router configuration
    sig { returns(T.anything) }
    def public_key
      result = PublicKey.call
      render_result(result, status_failure: 503)
    end

    # GET /node-info - Node metadata for dashboard display
    sig { returns(T.anything) }
    def info
      result = NodeInfo.call
      render_result(result)
    end

    # POST /register-peer - Register a WireGuard peer
    sig { returns(T.anything) }
    def register_peer
      public_key = params["public_key"]
      result = RegisterPeer.call(public_key: public_key.is_a?(String) ? public_key : nil)
      render_result(result)
    end

    # GET /subscribe - VMess subscription link for V2Ray clients
    sig { returns(T.anything) }
    def subscribe
      result = VmessSubscription.call
      headers = result.success? ? { "content-type" => "text/plain" } : {}
      render_result(result, headers: headers)
    end
  end
end
