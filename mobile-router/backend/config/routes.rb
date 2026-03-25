# typed: strict
# frozen_string_literal: true

module Kirei::Routing
  Router.add_routes(
    [
      # Health checks
      Route.new(verb: Verb::GET, path: "/livez", controller: Controllers::Health, action: "livez"),
      Route.new(verb: Verb::GET, path: "/healthz", controller: Controllers::Health, action: "healthz"),

      # API endpoints
      Route.new(verb: Verb::GET, path: "/api/status", controller: Controllers::Api, action: "status"),
      Route.new(verb: Verb::POST, path: "/api/mode", controller: Controllers::Api, action: "switch_mode"),
      Route.new(verb: Verb::POST, path: "/api/reconnect", controller: Controllers::Api, action: "reconnect"),
      Route.new(verb: Verb::POST, path: "/api/portal/verify", controller: Controllers::Api, action: "verify_portal"),
      Route.new(verb: Verb::POST, path: "/api/speedtest", controller: Controllers::Api, action: "run_speedtest"),
      Route.new(verb: Verb::GET, path: "/api/speedtest", controller: Controllers::Api, action: "speedtest_results"),

      # WiFi management
      Route.new(verb: Verb::GET, path: "/api/wifi", controller: Controllers::Wifi, action: "index"),
      Route.new(verb: Verb::POST, path: "/api/wifi", controller: Controllers::Wifi, action: "create"),
      Route.new(verb: Verb::DELETE, path: "/api/wifi/:id", controller: Controllers::Wifi, action: "delete"),
      Route.new(verb: Verb::POST, path: "/api/wifi/restart", controller: Controllers::Wifi, action: "restart"),
      Route.new(verb: Verb::POST, path: "/api/wifi/apply", controller: Controllers::Wifi, action: "apply"),
    ],
  )
end
