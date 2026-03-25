# typed: strict
# frozen_string_literal: true

class CurrentWifi
  extend T::Sig

  sig { returns(Kirei::Services::Result[WifiNetwork]) }
  def self.call
    ssid = `iwgetid -r 2>/dev/null`.strip
    return Kirei::Services::Result.new(errors: [err(code: "not_found", detail: "System doesn't report Host WiFi")]) if ssid.empty?

    wifi = WifiNetwork.find_by(ssid: ssid)
    return Kirei::Services::Result.new(result: wifi) if wifi

    Kirei::Services::Result.new(errors: [err(code: "not_found", detail: "WiFi Network record not found")])
  rescue StandardError => e
    Kirei::Services::Result.new(errors: [err(code: "internal_error", detail: e.message)])
  end

  sig { params(code: String, detail: String).returns(Kirei::Errors::JsonApiError) }
  private_class_method def self.err(code:, detail:)
    Kirei::Errors::JsonApiError.new(code: code, detail: detail)
  end
end
