# typed: strict
# frozen_string_literal: true

class RegisterPeer
  extend T::Sig

  sig { params(public_key: T.nilable(String)).returns(Kirei::Services::Result[T::Hash[Symbol, T.untyped]]) }
  def self.call(public_key:)
    unless public_key && WireguardPeerRegistry.valid_key?(public_key)
      return error("Valid WireGuard public key is required")
    end

    ip = WireguardPeerRegistry.local.address(public_key)
    return error("WireGuard peer is not registered") if ip.nil?

    Kirei::Services::Result.new(result: { assigned_ip: ip })
  rescue SystemCallError, WireguardPeerRegistry::Error
    ExitNodeApi.config.logger.error("Failed to read the WireGuard peer registry")
    error("WireGuard peer registry unavailable")
  end

  sig { params(message: String).returns(Kirei::Services::Result[T::Hash[Symbol, T.untyped]]) }
  private_class_method def self.error(message)
    Kirei::Services::Result.new(
      errors: [Kirei::Errors::JsonApiError.new(code: "registration_failed", detail: message)]
    )
  end
end
