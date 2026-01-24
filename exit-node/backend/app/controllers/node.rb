# typed: strict
# frozen_string_literal: true

module Controllers
  class Node < Base
    extend T::Sig

    # GET /public-key - WireGuard public key for mobile router configuration
    sig { returns(T.anything) }
    def public_key
      result = PublicKey.call

      if result.success?
        render(Oj.dump(result.result, mode: :compat), status: 200)
      else
        render(Oj.dump({ "errors" => result.errors.map(&:serialize) }, mode: :compat), status: 503)
      end
    end

    # GET /node-info - Node metadata for dashboard display
    sig { returns(T.anything) }
    def info
      result = NodeInfo.call

      render(Oj.dump(result.result, mode: :compat), status: 200)
    end

    # POST /register-peer - Register a WireGuard peer
    sig { returns(T.anything) }
    def register_peer
      public_key = params["public_key"]
      result = RegisterPeer.call(public_key: public_key)

      if result.success?
        render(Oj.dump(result.result, mode: :compat), status: 200)
      else
        render(Oj.dump({ "errors" => result.errors.map(&:serialize) }, mode: :compat), status: 400)
      end
    end
  end
end
