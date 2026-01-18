# typed: strict
# frozen_string_literal: true

class NodeInfo
  extend T::Sig

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { returns(ResultType) }
  def self.call
    name = ENV.fetch("NODE_NAME", "exit-node")
    location = ENV.fetch("NODE_LOCATION", "localhost")

    # Check which protocols are available
    protocols = []
    protocols << "wireguard" if wireguard_available?
    protocols << "v2ray" if v2ray_available?

    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
      result: {
        name: name,
        location: location,
        protocols: protocols,
      },
    )
  end

  sig { returns(T::Boolean) }
  def self.wireguard_available?
    # Check if WireGuard public key exists (indicates server is configured)
    File.exist?("/data/publickey")
  end

  sig { returns(T::Boolean) }
  def self.v2ray_available?
    # Check if V2Ray UUID exists (indicates server is configured)
    File.exist?("/data/uuid") || !ENV.fetch("V2RAY_UUID", "").empty?
  end
end
