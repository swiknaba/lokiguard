# typed: strict
# frozen_string_literal: true

# Generates a base64-encoded vmess:// subscription link.
# Compatible with V2RayN, ShadowRocket, V2RayXS, and other standard clients.
class VmessSubscription
  extend T::Sig

  sig { returns(Kirei::Services::Result[String]) }
  def self.call
    node_result = NodeInfo.call
    return Kirei::Services::Result.new(errors: node_result.errors) if node_result.failed?
    node = node_result.result

    uuid = T.cast(node.fetch(:uuid), T.nilable(String))
    ws_path = T.cast(node.fetch(:ws_path), T.nilable(String))
    if uuid.nil? || uuid.empty? || ws_path.nil? || ws_path.empty?
      return Kirei::Services::Result.new(errors: [Kirei::Errors::JsonApiError.new(code: "v2ray_not_configured")])
    end

    # Standard vmess link JSON format (V2RayN spec)
    vmess_config = {
      "v" => "2",
      "ps" => "#{node.fetch(:name)} (#{node.fetch(:location)})",
      "add" => node.fetch(:ip),
      "port" => node.fetch(:tls_port).to_s,
      "id" => uuid,
      "aid" => "0",
      "scy" => "auto",
      "net" => "ws",
      "type" => "none",
      "host" => node.fetch(:ip),
      "path" => ws_path,
      "tls" => "tls",
      "sni" => node.fetch(:ip),
    }

    encoded = Base64.strict_encode64(Oj.dump(vmess_config, mode: :compat))
    vmess_link = "vmess://#{encoded}"

    # Generate a "fake" unroutable node to display the version in the client UI
    version_config = vmess_config.merge({
      "ps" => "ℹ️ Version: #{Kirei::App.version}",
      "add" => "127.0.0.1",
      "port" => "0",
      "net" => "none",
    })
    version_encoded = Base64.strict_encode64(Oj.dump(version_config, mode: :compat))
    version_link = "vmess://#{version_encoded}"

    payload = [version_link, vmess_link]

    # Append VLESS+Reality links (Ghost Mode) if configured
    vless_result = VlessSubscription.call
    payload.concat(vless_result.result) if vless_result.success?

    subscription_body = Base64.strict_encode64(payload.join("\n"))

    Kirei::Services::Result.new(result: subscription_body)
  end
end
