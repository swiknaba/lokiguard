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
    if env["PATH_INFO"] == "/"
      [302, { "Location" => "/index.html" }, []]
    else
      @app.call(env)
    end
  end
end)

use(Rack::Static,
  urls: ["/css", "/js", "/images", "/favicon.ico", "/index.html", "/style.css", "/app.js"],
  root: "../frontend",
  index: "index.html",
  header_rules: [
    [:all, { "Cache-Control" => "public, max-age=86400" }],
  ],
)


# Launch the app
run(MobileRouterApi.new)
