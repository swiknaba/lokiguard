# typed: strict
# frozen_string_literal: true

module Services
  class PublicKey
    extend T::Sig

    WIREGUARD_DATA_PATH = T.let("/data", String)

    sig { returns(Kirei::Services::Result) }
    def self.call
      public_key_path = File.join(WIREGUARD_DATA_PATH, "publickey")

      unless File.exist?(public_key_path)
        ExitNodeApi.config.logger.error("WireGuard public key not found at #{public_key_path}")
        return Kirei::Services::Result.failure(error: "Public key not available")
      end

      public_key = File.read(public_key_path).strip
      node_ip = ENV.fetch("NODE_IP", "")
      wireguard_port = ENV.fetch("WIREGUARD_PORT", "51820")

      endpoint = node_ip.empty? ? nil : "#{node_ip}:#{wireguard_port}"

      Kirei::Services::Result.success(
        data: {
          public_key: public_key,
          endpoint: endpoint,
        },
      )
    rescue StandardError => e
      ExitNodeApi.config.logger.error("Failed to read public key: #{e.message}")
      Kirei::Services::Result.failure(error: "Failed to read public key")
    end
  end
end
