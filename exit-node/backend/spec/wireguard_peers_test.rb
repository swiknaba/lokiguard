# typed: false
# frozen_string_literal: true

require_relative "../app"
require "digest"
require "open3"
require "rack/mock"
require "rbconfig"
require "tmpdir"

# Catches open enrollment, PSK disclosure or rotation on retry,
# PSK reuse after removal, address collisions, and acceptance of a corrupt registry.
def registration(key)
  path = "/api/register-peer"
  Rack::MockRequest.new(ExitNodeApi.new).post(
    path,
    input: JSON.generate(public_key: key),
    "CONTENT_TYPE" => "application/json",
    "REQUEST_PATH" => path,
    "HTTP_HOST" => "node.example",
    "REMOTE_ADDR" => "192.0.2.1"
  )
end

def manage(action, key)
  output, status = Open3.capture2e(RbConfig.ruby, "bin/wireguard-peer", action, key)
  raise "Local #{action} command failed: #{output}" unless status.success?

  output
end

def psk_file(data, key)
  File.join(data, "psks", "#{Digest::SHA256.hexdigest(key)}.presharedkey")
end

def assert(condition, message)
  raise message unless condition
end

server_key = Base64.strict_encode64("s" * 32)
first_key = Base64.strict_encode64("a" * 32)
second_key = Base64.strict_encode64("b" * 32)

Dir.mktmpdir do |data|
  ENV["WIREGUARD_PEERS_DIR"] = data
  ENV["WIREGUARD_PSK_DIR"] = File.join(data, "psks")
  Dir.mkdir(ENV.fetch("WIREGUARD_PSK_DIR"), 0o700)
  ENV["WIREGUARD_PUBLIC_KEY_FILE"] = File.join(data, "server-publickey")
  File.write(ENV.fetch("WIREGUARD_PUBLIC_KEY_FILE"), "#{server_key}\n")

  assert(registration(first_key).status >= 400, "An unregistered peer received an address")

  output = manage("add", first_key)
  first_psk = File.read(psk_file(data, first_key)).chomp
  assert(Base64.strict_decode64(first_psk).bytesize == 32, "PSK must contain 32 bytes")
  assert((File.stat(psk_file(data, first_key)).mode & 0o777) == 0o600, "PSK file permissions must be private")
  assert(!output.include?(first_psk), "Adding a peer printed the PSK")
  router_path = "/data/wireguard/preshared-keys/#{Digest::SHA256.hexdigest(server_key)}.presharedkey"
  assert(output.include?(router_path), "Adding a peer did not print the router PSK path")

  response = registration(first_key)
  assert(response.status == 200, "A registered peer must be able to look up its address")
  assert(JSON.parse(response.body) == { "assigned_ip" => "10.66.66.2" }, "Registration returned unexpected fields")

  manage("add", first_key)
  assert(File.read(psk_file(data, first_key)).chomp == first_psk, "Adding a peer again replaced its PSK")
  assert(JSON.parse(registration(first_key).body)["assigned_ip"] == "10.66.66.2",
         "Adding a peer again changed its address")

  manage("add", second_key)
  assert(File.read(psk_file(data, second_key)).chomp != first_psk, "Two peers share a PSK")
  assert(JSON.parse(registration(second_key).body)["assigned_ip"] == "10.66.66.3", "Two peers share an address")

  manage("remove", first_key)
  assert(registration(first_key).status >= 400, "A removed peer can still look up its address")
  assert(!File.exist?(psk_file(data, first_key)), "Removal kept the PSK file")
  manage("add", first_key)
  assert(File.read(psk_file(data, first_key)).chomp != first_psk, "A peer added after removal reused the revoked PSK")

  File.write(File.join(data, "wireguard-peers.txt"), "not-a-record\n", mode: "a")
  assert(registration(second_key).status >= 400, "A corrupt registry was accepted")

  # WireGuard refuses a symlinked registry, so the API must not hand out its addresses.
  registry = File.join(data, "wireguard-peers.txt")
  File.write(File.join(data, "elsewhere.txt"), "#{second_key}:10.66.66.3\n")
  File.delete(registry)
  File.symlink(File.join(data, "elsewhere.txt"), registry)
  assert(registration(second_key).status >= 400, "A symlink was accepted as the registry")
end

puts "WireGuard peer lifecycle checks passed"
