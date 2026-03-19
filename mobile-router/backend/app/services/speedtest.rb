# typed: strict
# frozen_string_literal: true

class Speedtest
  extend T::Sig

  MAX_RESULTS = T.let(20, Integer)
  EXIT_NODE_IP_FILE = T.let("/var/run/lokiguard/resolved-ip", String)
  CURRENT_MODE_FILE = T.let("/var/run/lokiguard/current-mode", String)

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
      run_test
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

  sig { void }
  private_class_method def self.run_test
    mode = File.exist?(CURRENT_MODE_FILE) ? File.read(CURRENT_MODE_FILE).strip : "off"

    parsed = {
      "mode" => mode,
      "raw" => run_curl("--interface wlan0"),
      "vpn" => run_curl(""), # Empty args means it uses default route (VPN)
      "latency" => run_latency,
      "dns" => run_dns,
      "wifi_signal" => fetch_wifi_signal,
    }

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

  sig { params(extra_args: String).returns(T::Hash[String, T.untyped]) }
  private_class_method def self.run_curl(extra_args)
    gw_output = `ip -4 route show default dev wlan0 2>/dev/null`
    gw_match = gw_output.match(/via\s+(\d+\.\d+\.\d+\.\d+)/)
    hotel_dns = gw_match[1] if gw_match
    hotel_dns ||= ""

    nslookup_cmd = hotel_dns.empty? ? "nslookup speed.cloudflare.com" : "nslookup speed.cloudflare.com #{hotel_dns}"
    ns_output = `#{nslookup_cmd} 2>/dev/null`

    ip_raw = ""
    # Extract ALL IPv4 addresses and skip the DNS server's IP
    ns_output.scan(/Address:\s+(\d+\.\d+\.\d+\.\d+)/).each do |match|
      ip = match[0].to_s
      next if ip == hotel_dns || ip.start_with?("127.", "192.168.", "10.")
      ip_raw = ip
      break
    end

    resolve_arg = ip_raw.empty? ? "" : "--resolve speed.cloudflare.com:443:#{ip_raw}"

    format_str = '{"time_total":%{time_total},"time_connect":%{time_connect},"time_dns":%{time_namelookup},"download_mbps":%{speed_download}}'
    cmd = "curl -s -w '#{format_str}' -o /dev/null --max-time 10 #{resolve_arg} #{extra_args} https://speed.cloudflare.com/__down?bytes=10000000"

    output = `#{cmd}`

    if output.include?("{")
      data = T.cast(Oj.load(output.strip, mode: :compat), T::Hash[String, T.untyped])

      mbps = ((data["download_mbps"].to_f * 8.0) / 1_000_000.0).round(2)

      {
        "time_total" => data["time_total"].to_f,
        "time_connect" => data["time_connect"].to_f,
        "time_dns" => data["time_dns"].to_f,
        "download_mbps" => mbps,
      }
    else
      { "download_mbps" => 0.0, "time_total" => 0.0, "time_connect" => 0.0, "time_dns" => 0.0 }
    end
  rescue StandardError
    { "download_mbps" => 0.0, "time_total" => 0.0, "time_connect" => 0.0, "time_dns" => 0.0 }
  end

  sig { returns(T::Hash[String, T.untyped]) }
  private_class_method def self.run_latency
    exit_node_raw = File.exist?(EXIT_NODE_IP_FILE) ? File.read(EXIT_NODE_IP_FILE).strip : "9.9.9.9"
    exit_node = exit_node_raw.split(":").first
    exit_node = "9.9.9.9" if exit_node.nil? || exit_node.empty?
    cmd = "ping -c 5 -W 3 #{exit_node} 2>&1"
    output = `#{cmd}`

    loss_match = output.match(/(\d+)% packet loss/)
    loss = loss_match ? loss_match[1].to_i : 100

    rtt_match = output.match(/min\/avg\/max[^\s=]* = [^\/]+\/([^\/]+)\//)
    rtt = rtt_match ? rtt_match[1].to_f : 0.0

    {
      "packet_loss" => loss,
      "avg_ms" => rtt,
    }
  rescue StandardError
    { "packet_loss" => 100, "avg_ms" => 0.0 }
  end

  sig { returns(T::Hash[String, T.untyped]) }
  private_class_method def self.run_dns
    start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    `nslookup example.com > /dev/null 2>&1`
    end_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    { "dns_ms" => ((end_time - start_time) * 1000.0).round(2) }
  end

  sig { returns(String) }
  private_class_method def self.fetch_wifi_signal
    output = `iw dev wlan0 station dump 2>/dev/null`
    match = output.match(/signal:\s+(-\d+)\s+dBm/)
    match ? match[1].to_s : "unknown"
  rescue StandardError
    "unknown"
  end
end
