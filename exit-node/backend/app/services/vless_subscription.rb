# typed: strict
# frozen_string_literal: true

# Generates vless:// share links for VLESS+Reality (Ghost Mode).
# Compatible with V2RayN, V2RayNG, Shadowrocket, and Clash Meta.
#
# One link per SNI preset so the user gets all cover-site options in their client.
# The @address uses the direct hostname (WIREGUARD_IP), not Cloudflare-proxied domain,
# because Reality connects directly to the exit node.
class VlessSubscription
  extend T::Sig

  # All supported cover-site SNIs with display labels
  SNI_PRESETS = T.let({
    "web.whatsapp.com" => "WhatsApp",
    "teams.live.com" => "Teams",
    "slack.com" => "Slack",
    "discord.com" => "Discord",
  }.freeze, T::Hash[String, String])

  sig { returns(Kirei::Services::Result[T::Array[String]]) }
  def self.call
    node_result = NodeInfo.call
    return Kirei::Services::Result.new(errors: node_result.errors) if node_result.failed?
    node = node_result.result

    vless = T.cast(node.fetch(:vless), T::Hash[Symbol, T.untyped])
    uuid = T.cast(vless.fetch(:uuid), T.nilable(String))
    public_key = T.cast(vless.fetch(:public_key), T.nilable(String))
    short_id = T.cast(vless.fetch(:short_id), T.nilable(String))

    if uuid.nil? || uuid.empty? || public_key.nil? || public_key.empty?
      return Kirei::Services::Result.new(errors: [
        Kirei::Errors::JsonApiError.new(code: "vless_not_configured"),
      ])
    end

    # VLESS+Reality connects directly — use the DNS-only hostname, not Cloudflare-proxied
    server = ENV.fetch("WIREGUARD_IP", ENV.fetch("NODE_IP", ""))
    port = vless.fetch(:port, 443)
    node_name = "#{node.fetch(:name)} (#{node.fetch(:location)})"

    links = SNI_PRESETS.map do |sni, label|
      params = URI.encode_www_form({
        "type" => "tcp",
        "security" => "reality",
        "sni" => sni,
        "fp" => "chrome",
        "pbk" => public_key,
        "sid" => short_id.to_s,
        "flow" => "xtls-rprx-vision",
      })
      remark = URI.encode_www_form_component("#{node_name} Ghost (#{label})")
      "vless://#{uuid}@#{server}:#{port}?#{params}##{remark}"
    end

    Kirei::Services::Result.new(result: links)
  end
end
