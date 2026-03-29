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
    if uuid.nil? || uuid.empty?
      return Kirei::Services::Result.new(errors: [Kirei::Errors::JsonApiError.new(code: "v2ray_uuid_missing")])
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
      "path" => T.cast(node.fetch(:ws_path), String),
      "tls" => "tls",
      "sni" => node.fetch(:ip),
    }

    encoded = Base64.strict_encode64(Oj.dump(vmess_config, mode: :compat))
    vmess_link = "vmess://#{encoded}"
    subscription_body = Base64.strict_encode64(vmess_link)

    Kirei::Services::Result.new(result: subscription_body)
  end
end
