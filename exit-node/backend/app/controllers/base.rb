# typed: strict
# frozen_string_literal: true

module Controllers
  class Base < Kirei::Controller
    extend T::Sig

    before do
      env = Kirei::Routing::Router.instance.current_env

      unless env.nil?
        country = env["HTTP_CF_IPCOUNTRY"]
        client_ip = env["HTTP_CF_CONNECTING_IP"]

        Kirei::Logging::Logger.call(
          level: Kirei::Logging::Level::INFO,
          label: "Cloudflare request",
          meta: {
            "cf_country" => country || "unknown",
            "cf_client_ip" => client_ip || "unknown",
            "path" => env["PATH_INFO"],
          },
        )
      end
    end
  end
end
