# typed: false
# frozen_string_literal: true

require_relative("app")

# Load middlewares here
use(Rack::Reloader, 0) if MobileRouterApi.environment == "development"

# Serve static files from the public directory (frontend)
# Backend is in /app (Docker) or mobile-router/backend (Local)
# Frontend is in /frontend (Docker) or mobile-router/frontend (Local)
# So "../frontend" works in both environments.
# Redirect / to /index.html
use(Class.new do
  def initialize(app)
    @app = app
  end

  def call(env)
    case env["PATH_INFO"]
    when "/"
      [302, { "Location" => "/index.html" }, []]
    when "/desktop"
      novnc_port = ENV.fetch("NOVNC_PORT", "6080")
      host = env["HTTP_HOST"]&.split(":")&.first || "192.168.4.1"
      [302, { "Location" => "http://#{host}:#{novnc_port}/vnc.html?autoconnect=true&resize=remote" }, []]
    else
      @app.call(env)
    end
  end
end)

use(Rack::Static,
  urls: ["/css", "/js", "/images", "/favicon.ico", "/index.html", "/wifi.html", "/style.css", "/app.js", "/wifi.js"],
  root: "../frontend",
  index: "index.html",
  header_rules: [
    [:all, { "Cache-Control" => "public, max-age=86400" }],
  ],
)


# Launch the app
run(MobileRouterApi.new)
