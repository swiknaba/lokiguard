# typed: strict
# frozen_string_literal: true

class PublicKey
  extend T::Sig

  WIREGUARD_DATA_PATH = T.let("/wireguard", String)
  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { returns(ResultType) }
  def self.call
    public_key_path = File.join(WIREGUARD_DATA_PATH, "publickey")

    unless File.exist?(public_key_path)
      ExitNodeApi.config.logger.error("WireGuard public key not found at #{public_key_path}")
      return error_result("Public key not available")
    end

    public_key = File.read(public_key_path).strip
    # Use WIREGUARD_IP for direct UDP access (NODE_IP may resolve to Cloudflare proxy)
    node_ip = ENV.fetch("WIREGUARD_IP") { ENV.fetch("NODE_IP", "") }
    wireguard_port = ENV.fetch("WIREGUARD_PORT", "51820")

    endpoint = node_ip.empty? ? nil : "#{node_ip}:#{wireguard_port}"

    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
      result: {
        public_key: public_key,
        endpoint: endpoint,
      },
    )
  rescue StandardError => e
    ExitNodeApi.config.logger.error("Failed to read public key: #{e.message}")
    error_result("Failed to read public key")
  end

  sig { params(message: String).returns(ResultType) }
  def self.error_result(message)
    error = Kirei::Errors::JsonApiError.new(code: "public_key_error", detail: message, source: nil)
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(errors: [error])
  end
end
