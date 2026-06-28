# typed: strict
# frozen_string_literal: true

class NodeInfo
  extend T::Sig

  sig { returns(Kirei::Services::Result[T::Hash[Symbol, T.untyped]]) }
  def self.call
    name = ENV.fetch("NODE_NAME", "exit-node")
    location = ENV.fetch("NODE_LOCATION", "localhost")

    protocols = []
    protocols << "wireguard" if wireguard_available?
    protocols << "v2ray" if v2ray_available?
    protocols << "vless-reality" if vless_available?

    v2ray_uuid = ENV.fetch("V2RAY_UUID") do
      File.read("/v2ray/uuid").strip rescue nil
    end

    ws_path = ENV.fetch("V2RAY_WS_PATH") do
      File.read("/v2ray/ws_path").strip rescue nil
    end

    vless_uuid = ENV.fetch("VLESS_UUID") do
      File.read("/xray-vless/uuid").strip rescue nil
    end
    vless_public_key = File.read("/xray-vless/public_key").strip rescue nil
    vless_short_id = File.read("/xray-vless/short_id").strip rescue nil

    result = {
      name: name,
      location: location,
      protocols: protocols,
      uuid: v2ray_uuid,
      ws_path: ws_path,
      tls_port: ENV.fetch("V2RAY_TLS_PORT", "443").to_i,
      mkcp_port: ENV.fetch("V2RAY_UDP_PORT", "8443").to_i,
      # Cloudflare-proxied domain for V2Ray (HTTPS/WSS)
      ip: ENV.fetch("NODE_IP", ""),
      # Direct IP/hostname for WireGuard (UDP, can't go through Cloudflare)
      wireguard_ip: ENV.fetch("WIREGUARD_IP", ENV.fetch("NODE_IP", "")),
      # VLESS+Reality (direct connection, bypasses Cloudflare)
      vless: {
        uuid: vless_uuid,
        public_key: vless_public_key,
        short_id: vless_short_id,
        port: 443,
      },
    }

    Kirei::Services::Result.new(result: result)
  end

  sig { returns(T::Boolean) }
  def self.wireguard_available?
    File.exist?("/wireguard/publickey") || File.exist?("/data/publickey")
  end

  sig { returns(T::Boolean) }
  def self.v2ray_available?
    File.exist?("/v2ray/uuid") || !ENV.fetch("V2RAY_UUID", "").empty?
  end

  sig { returns(T::Boolean) }
  def self.vless_available?
    File.exist?("/xray-vless/uuid") || !ENV.fetch("VLESS_UUID", "").empty?
  end
end
