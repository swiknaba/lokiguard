# typed: strict
# frozen_string_literal: true

class Speedtest
  extend T::Sig

  SCRIPT_PATH = T.let("/opt/lokiguard/scripts/speedtest.sh", String)
  MAX_RESULTS = T.let(20, Integer)

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  # In-memory ring buffer for test results
  @@results = T.let([], T::Array[T::Hash[Symbol, T.untyped]]) # rubocop:disable Style/ClassVars
  @@running = T.let(false, T::Boolean) # rubocop:disable Style/ClassVars

  sig { params(type: String).returns(ResultType) }
  def self.call(type: "all")
    if @@running
      return Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
        errors: [Kirei::Errors::JsonApiError.new(
          code: "test_in_progress",
          detail: "A speed test is already running",
          source: nil,
        )],
      )
    end

    @@running = true # rubocop:disable Style/ClassVars

    # Run in background thread so the API responds immediately
    Thread.new do
      run_test(type)
    ensure
      @@running = false # rubocop:disable Style/ClassVars
    end

    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
      result: { status: "running", type: type },
    )
  end

  sig { returns(T::Hash[Symbol, T.untyped]) }
  def self.results
    { running: @@running, results: @@results }
  end

  sig { params(type: String).void }
  private_class_method def self.run_test(type)
    output = `bash #{SCRIPT_PATH} #{type} 2>&1`
    parsed = Oj.load(output.strip, mode: :compat)

    entry = {
      "timestamp" => Time.now.utc.iso8601,
      "results" => parsed,
    }

    @@results.unshift(entry)
    @@results.pop if @@results.length > MAX_RESULTS
  rescue StandardError => e
    @@results.unshift({
      "timestamp" => Time.now.utc.iso8601,
      "results" => { "error" => e.message },
    })
  end
end
