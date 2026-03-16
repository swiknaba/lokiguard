# typed: strict
# frozen_string_literal: true

require "net/http"
require "uri"
require "json"
require "socket"

class RegisterPeer
  extend T::Sig

  WIREGUARD_SUBNET = T.let("10.66.66", String)
  PEERS_FILE = T.let("/data/peers.txt", String)

  ResultType = T.type_alias { Kirei::Services::Result[T::Hash[Symbol, T.untyped]] }

  sig { params(public_key: T.nilable(String)).returns(ResultType) }
  def self.call(public_key:)
    return error("Public key is required") if public_key.nil? || public_key.strip.empty?

    # Validate public key format (base64, 44 chars with = padding)
    unless public_key.match?(/\A[A-Za-z0-9+\/]{43}=\z/)
      return error("Invalid public key format")
    end

    # Read existing peers to assign next IP
    existing_peers = load_peers

    # Check if peer already registered
    if existing_peers.key?(public_key.strip)
      assigned_ip = T.must(existing_peers[public_key.strip])
      status = "already_registered"
    else
      # Assign next available IP (start at .2, .1 is server)
      next_id = existing_peers.size + 2
      assigned_ip = "#{WIREGUARD_SUBNET}.#{next_id}"
      status = "registered"
    end

    # Add peer to WireGuard via Docker Engine API over Unix socket
    # (avoids 600MB docker-cli dependency)
    success = docker_exec(
      "lokiguard-wireguard",
      ["wg", "set", "wg0", "peer", public_key.strip, "allowed-ips", "#{assigned_ip}/32"],
    )

    unless success
      ExitNodeApi.config.logger.error("Failed to add peer: #{public_key[0..8]}...")
      return error("Failed to register peer")
    end

    # Persist peer only if it's new
    save_peer(public_key.strip, assigned_ip) if status == "registered"

    ExitNodeApi.config.logger.info("Peer #{public_key[0..8]}... now active -> #{assigned_ip}")
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
      result: { assigned_ip: assigned_ip, status: status }
    )
  rescue StandardError => e
    ExitNodeApi.config.logger.error("Peer registration error: #{e.message}")
    error("Registration failed: #{e.message}")
  end

  sig { returns(T::Hash[String, String]) }
  private_class_method def self.load_peers
    return {} unless File.exist?(PEERS_FILE)

    peers = {}
    File.readlines(PEERS_FILE).each do |line|
      key, ip = line.strip.split(":")
      peers[key] = ip if key && ip
    end
    peers
  end

  sig { params(public_key: String, ip: String).void }
  private_class_method def self.save_peer(public_key, ip)
    File.open(PEERS_FILE, "a") { _1.puts("#{public_key}:#{ip}") }
  end

  # Execute a command inside a running Docker container via the Engine API.
  # Uses the Unix socket at /var/run/docker.sock (mounted as a volume).
  sig { params(container: String, cmd: T::Array[String]).returns(T::Boolean) }
  private_class_method def self.docker_exec(container, cmd)
    socket_path = "/var/run/docker.sock"

    # Step 1: Create exec instance
    create_body = Oj.dump({ "Cmd" => cmd, "AttachStdout" => true, "AttachStderr" => true }, mode: :compat)
    create_response = docker_api_request(
      socket_path,
      "POST",
      "/containers/#{container}/exec",
      create_body,
    )
    return false unless create_response.is_a?(Net::HTTPSuccess)

    exec_id = Oj.load(create_response.body, mode: :compat)["Id"]
    return false if exec_id.nil?

    # Step 2: Start exec
    start_body = Oj.dump({ "Detach" => false, "Tty" => false }, mode: :compat)
    start_response = docker_api_request(socket_path, "POST", "/exec/#{exec_id}/start", start_body)
    start_response.is_a?(Net::HTTPOK)
  rescue StandardError => e
    ExitNodeApi.config.logger.error("Docker exec failed: #{e.message}")
    false
  end

  sig { params(socket_path: String, method: String, path: String, body: String).returns(Net::HTTPResponse) }
  private_class_method def self.docker_api_request(socket_path, method, path, body)
    socket = UNIXSocket.new(socket_path)
    request = "#{method} #{path} HTTP/1.1\r\n" \
              "Host: localhost\r\n" \
              "Content-Type: application/json\r\n" \
              "Content-Length: #{body.bytesize}\r\n" \
              "\r\n" \
              "#{body}"
    socket.write(request)

    # Parse HTTP response
    status_line = T.must(socket.gets)
    _version, status_code, = status_line.split(" ", 3)
    headers = {}
    while (line = socket.gets) && line.strip != ""
      key, value = line.split(": ", 2)
      headers[T.must(key).downcase] = T.must(value).strip
    end

    response_body = headers["content-length"] ? (socket.read(headers["content-length"].to_i) || "") : ""
    socket.close

    # Build a Net::HTTPResponse-like object
    code = status_code.to_i
    if code >= 200 && code < 300
      response = Net::HTTPOK.new("1.1", status_code, "OK")
    else
      response = Net::HTTPInternalServerError.new("1.1", status_code, "Error")
    end
    response.instance_variable_set(:@body, response_body)
    response.instance_variable_set(:@read, true)
    response
  end

  sig { params(message: String).returns(ResultType) }
  private_class_method def self.error(message)
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
      errors: [Kirei::Errors::JsonApiError.new(code: "registration_failed", detail: message)]
    )
  end
end
