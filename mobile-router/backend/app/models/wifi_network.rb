# typed: strict
# frozen_string_literal: true

class WifiNetwork < T::Struct
  extend T::Sig
  include Kirei::Model

  const :id, String
  const :ssid, String
  const :password, T.nilable(String) # safe to serialize since this is on the local device only
  const :regulatory_domain, String, default: "DE"
  const :created_at, String
  const :updated_at, String

  sig { returns(T.nilable(WifiNetwork)) }
  def self.current
    wifi = CurrentWifi.call
    return wifi.result if wifi.success?

    MobileRouterApi.config.logger.error(wifi.errors.map(&:serialize).to_json)
    nil
  end
end
