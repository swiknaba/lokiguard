# typed: strict
# frozen_string_literal: true

module Controllers
  class Wifi < Base
    sig { returns(T.anything) }
    def restart
      result = RestartWifi.call
      render_result(result, status_failure: 500)
    end

    sig { returns(T.anything) }
    def index
      current_wifi = WifiNetwork.current
      networks = WifiNetwork.resolve(WifiNetwork.query.order(Sequel.desc(:created_at))).map do |net|
        is_current = current_wifi&.id == net.id
        {
          id: net.id,
          ssid: net.ssid,
          regulatory_domain: net.regulatory_domain,
          created_at: net.created_at,
          is_current: is_current,
        }
      end
      render_json({ networks: networks })
    end

    sig { returns(T.anything) }
    def create
      ssid = params.fetch("ssid", nil)&.strip
      password = params.fetch("password", nil)&.strip
      regulatory_domain = params.fetch("regulatory_domain", "DE")&.strip

      if ssid.nil? || ssid.empty?
        err = Kirei::Errors::JsonApiError.new(code: "validation_error", detail: "SSID is required")
        return render_error([err], status: 422)
      end

      existing = WifiNetwork.find_by(ssid: ssid)
      return render_json({ network: { id: existing.id, ssid: existing.ssid } }, status: 200) if existing

      now = Time.now.to_s
      network = WifiNetwork.create(
        id: WifiNetwork.generate_human_id,
        ssid: ssid,
        password: password,
        regulatory_domain: regulatory_domain,
        created_at: now,
        updated_at: now,
      )

      render_json({ network: { id: network.id, ssid: network.ssid } }, status: 201)
    end

    sig { returns(T.anything) }
    def delete
      id = params.fetch("id", nil)
      network = WifiNetwork.find_by(id: id)
      return Kirei::Routing::Base::NOT_FOUND unless network

      network.delete

      render_json({ deleted: true }, status: 200)
    end

    sig { returns(T.anything) }
    def apply
      result = WifiApply.call
      render_result(result, status_failure: 500)
    end
  end
end
