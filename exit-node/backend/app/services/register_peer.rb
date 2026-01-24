# typed: strict
# frozen_string_literal: true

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
      existing_ip = T.must(existing_peers[public_key.strip])
      ExitNodeApi.config.logger.info("Peer already registered: #{public_key[0..8]}... -> #{existing_ip}")
      return Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
        result: { assigned_ip: existing_ip, status: "already_registered" }
      )
    end

    # Assign next available IP (start at .2, .1 is server)
    next_id = existing_peers.size + 2
    assigned_ip = "#{WIREGUARD_SUBNET}.#{next_id}"

    # Add peer to WireGuard via docker exec (containers are isolated)
    # We use the Docker socket mounted in this container to talk to the WireGuard container
    success = system(
      "docker", "exec", "lokiguard-wireguard",
      "wg", "set", "wg0", "peer", public_key.strip, "allowed-ips", "#{assigned_ip}/32"
    )
    
    unless success
      ExitNodeApi.config.logger.error("Failed to add peer: #{public_key[0..8]}...")
      return error("Failed to register peer")
    end

    # Persist peer
    save_peer(public_key.strip, assigned_ip)

    ExitNodeApi.config.logger.info("Registered new peer: #{public_key[0..8]}... -> #{assigned_ip}")
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
      result: { assigned_ip: assigned_ip, status: "registered" }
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
      peers[T.must(key)] = T.must(ip) if key && ip
    end
    peers
  end

  sig { params(public_key: String, ip: String).void }
  private_class_method def self.save_peer(public_key, ip)
    File.open(PEERS_FILE, "a") { |f| f.puts("#{public_key}:#{ip}") }
  end

  sig { params(message: String).returns(ResultType) }
  private_class_method def self.error(message)
    Kirei::Services::Result[T::Hash[Symbol, T.untyped]].new(
      errors: [Kirei::Errors::JsonApiError.new(code: "registration_failed", detail: message)]
    )
  end
end
