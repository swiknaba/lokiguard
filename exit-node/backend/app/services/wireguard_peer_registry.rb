# typed: strict
# frozen_string_literal: true

require "base64"
require "digest"
require "fileutils"
require "ipaddr"
require "securerandom"
require "tempfile"

# Stores registered WireGuard peers. The API only looks up addresses. Only the operator command writes
# the registry and the PSK files, which the API cannot read.
class WireguardPeerRegistry
  extend T::Sig

  class Error < StandardError; end

  KEY_FORMAT = %r{\A[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=\z}
  ZERO_KEY = /\AA{43}=\z/
  REGISTRY_FILE = "wireguard-peers.txt"

  sig { returns(WireguardPeerRegistry) }
  def self.local
    new(
      directory: ENV.fetch("WIREGUARD_PEERS_DIR", "/peers"),
      psk_directory: ENV.fetch("WIREGUARD_PSK_DIR", "/psks"),
    )
  end

  sig { params(key: String).returns(T::Boolean) }
  def self.valid_key?(key)
    KEY_FORMAT.match?(key) && !ZERO_KEY.match?(key)
  end

  sig { params(key: String).returns(String) }
  def self.key_id(key)
    Digest::SHA256.hexdigest(key)
  end

  sig { params(directory: String, psk_directory: String).void }
  def initialize(directory:, psk_directory:)
    @directory = directory
    @psk_directory = psk_directory
    @registry_path = T.let(File.join(directory, REGISTRY_FILE), String)
  end

  sig { params(key: String).returns(T.nilable(String)) }
  def address(key)
    read[key]
  end

  # Returns the PSK file path. Adding a registered peer again keeps its PSK and address.
  sig { params(key: String).returns(String) }
  def add(key)
    raise Error, "Invalid WireGuard public key" unless self.class.valid_key?(key)

    path = psk_path(key)
    locked do
      peers = read
      if peers.key?(key)
        validate_psk(path)
      else
        ip = next_ip(peers)
        FileUtils.mkdir_p(File.dirname(path), mode: 0o700)
        # A new registration always gets a new PSK, also after a removal.
        atomic_write(path, "#{Base64.strict_encode64(SecureRandom.random_bytes(32))}\n")
        peers[key] = ip
        write(peers)
      end
    end
    path
  end

  sig { params(key: String).void }
  def remove(key)
    raise Error, "Invalid WireGuard public key" unless self.class.valid_key?(key)

    locked do
      peers = read
      raise Error, "WireGuard peer is not registered" unless peers.delete(key)

      write(peers)
      FileUtils.rm_f(psk_path(key))
    end
  end

  private

  sig { params(block: T.proc.void).void }
  def locked(&block)
    File.open(File.join(@directory, "wireguard-peers.lock"), File::RDWR | File::CREAT, 0o600) do |lock|
      lock.flock(File::LOCK_EX)
      block.call
    end
  end

  sig { params(key: String).returns(String) }
  def psk_path(key)
    File.join(@psk_directory, "#{self.class.key_id(key)}.presharedkey")
  end

  sig { returns(T::Hash[String, String]) }
  def read
    peers = T.let({}, T::Hash[String, String])
    # Match render-peers.sh: only an absent registry means "no peers".
    stat = File.lstat(@registry_path)
    raise Error, "Invalid WireGuard peer registry" unless stat.file?

    File.foreach(@registry_path, mode: "rb").with_index(1) do |line, number|
      key, ip, extra = line.delete_suffix("\n").split(":", 3)
      unless key && ip && extra.nil? && self.class.valid_key?(key) && ipv4?(ip) && !peers.key?(key) && !peers.value?(ip)
        raise Error, "Invalid or duplicate WireGuard peer record on line #{number}"
      end

      peers[key] = ip
    end
    peers
  rescue Errno::ENOENT
    {}
  end

  sig { params(ip: String).returns(T::Boolean) }
  def ipv4?(ip)
    address = IPAddr.new(ip)
    address.ipv4? && address.to_s == ip
  rescue IPAddr::InvalidAddressError
    false
  end

  sig { params(peers: T::Hash[String, String]).returns(String) }
  def next_ip(peers)
    server_ip = ENV.fetch("WIREGUARD_SERVER_IP", "10.66.66.1")
    raise Error, "Invalid WireGuard server address" unless ipv4?(server_ip)

    prefix = server_ip.rpartition(".").first
    occupied = peers.values.to_set
    (2..254).each do |host|
      ip = "#{prefix}.#{host}"
      return ip unless ip == server_ip || occupied.include?(ip)
    end
    raise Error, "No WireGuard peer addresses remain"
  end

  sig { params(path: String).void }
  def validate_psk(path)
    stat = File.lstat(path)
    if stat.file? && stat.uid == Process.euid && (stat.mode & 0o7777) == 0o600 && stat.size == 45
      contents = File.binread(path)
      return if contents.end_with?("\n") && self.class.valid_key?(contents.delete_suffix("\n"))
    end
    raise Error, "Invalid or missing WireGuard PSK file"
  rescue Errno::ENOENT
    raise Error, "Invalid or missing WireGuard PSK file"
  end

  sig { params(peers: T::Hash[String, String]).void }
  def write(peers)
    atomic_write(@registry_path, peers.map { |key, ip| "#{key}:#{ip}\n" }.join)
  end

  sig { params(path: String, contents: String).void }
  def atomic_write(path, contents)
    directory = File.dirname(path)
    Tempfile.create(".wireguard-", directory) do |file|
      file.write(contents)
      file.fsync
      File.rename(file.path, path)
      File.open(directory, &:fsync)
    end
  end
end
