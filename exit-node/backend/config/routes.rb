# typed: strict
# frozen_string_literal: true

module Kirei::Routing
  Router.add_routes(
    [
      # Health checks
      Route.new(
        verb: Verb::GET,
        path: "/api/livez",
        controller: Controllers::Health,
        action: "livez",
      ),
      Route.new(
        verb: Verb::GET,
        path: "/api/healthz",
        controller: Controllers::Health,
        action: "healthz",
      ),
      # Node information
      Route.new(
        verb: Verb::GET,
        path: "/api/public-key",
        controller: Controllers::Node,
        action: "public_key",
      ),
      Route.new(
        verb: Verb::GET,
        path: "/api/node-info",
        controller: Controllers::Node,
        action: "info",
      ),
      # Peer registration
      Route.new(
        verb: Verb::POST,
        path: "/api/register-peer",
        controller: Controllers::Node,
        action: "register_peer",
      ),
      # VMess subscription for V2Ray desktop clients
      Route.new(
        verb: Verb::GET,
        path: "/api/subscribe",
        controller: Controllers::Node,
        action: "subscribe",
      ),
    ],
  )
end
