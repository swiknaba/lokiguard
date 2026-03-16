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

    # V2Ray details (read from mounted /v2ray volume)
    v2ray_uuid = ENV.fetch("V2RAY_UUID") do
      File.read("/v2ray/uuid").strip rescue nil
    end
    ws_path = ENV.fetch("V2RAY_WS_PATH") do
      File.read("/v2ray/ws_path").strip rescue nil
    end

    result = {
      name: name,
      location: location,
      protocols: protocols,
      # V2Ray details
      uuid: v2ray_uuid,
      ws_path: ws_path,
      tls_port: ENV.fetch("V2RAY_TLS_PORT", "443").to_i,
      mkcp_port: ENV.fetch("V2RAY_UDP_PORT", "8443").to_i,
      # Cloudflare-proxied domain for V2Ray (HTTPS/WSS)
      ip: ENV.fetch("NODE_IP", ""),
      # Direct IP/hostname for WireGuard (UDP, can't go through Cloudflare)
      wireguard_ip: ENV.fetch("WIREGUARD_IP", ENV.fetch("NODE_IP", "")),
    }

    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(result: result)
  end

  sig { returns(T::Boolean) }
  def self.wireguard_available?
    # Check if WireGuard public key exists (indicates server is configured)
    File.exist?("/wireguard/publickey") || File.exist?("/data/publickey")
  end

  sig { returns(T::Boolean) }
  def self.v2ray_available?
    # Check if V2Ray UUID exists (indicates server is configured)
    File.exist?("/v2ray/uuid") || !ENV.fetch("V2RAY_UUID", "").empty?
  end
end
