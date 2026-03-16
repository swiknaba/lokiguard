# typed: strict
# frozen_string_literal: true

module Controllers
  class Base < Kirei::Controller
    extend T::Sig

    before do
      country = T.unsafe(self).request.env["HTTP_CF_IPCOUNTRY"]
      client_ip = T.unsafe(self).request.env["HTTP_CF_CONNECTING_IP"]

      next if country.nil? && client_ip.nil?

      Kirei::Logging::Logger.call(
        level: Kirei::Logging::Level::INFO,
        label: "Cloudflare request",
        meta: {
          "cf_country" => country || "unknown",
          "cf_client_ip" => client_ip || "unknown",
          "path" => T.unsafe(self).request.env["PATH_INFO"],
        },
      )
    end
  end
end
