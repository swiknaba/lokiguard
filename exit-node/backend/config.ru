# typed: false
# frozen_string_literal: true

require_relative("app")

# Load middlewares here
use(Rack::Reloader, 0) if ExitNodeApi.environment == "development"

# Launch the app
run(ExitNodeApi.new)

# "use" all controllers
# store all routes in a global variable to render (localhost only)
# put "booted" statement
