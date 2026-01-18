# typed: false

workers_count = Integer(ENV['WEB_CONCURRENCY'] || 0)
workers workers_count
threads_count = Integer(ENV['RAILS_MAX_THREADS'] || 5)
threads threads_count, threads_count

# don't hang up after 60 seconds (Puma's default) when debugging locally
if ENV['RAILS_ENV'] == 'development'
  worker_timeout 3600 # seconds
end

port        ENV['PORT']     || 3000
environment ENV['RACK_ENV'] || 'development'

# ensure that the AWS ALB has the timeout set to 60 seconds or less
persistent_timeout Integer(ENV['KEEP_ALIVE_TIMEOUT'] || 60)

plugin :tmp_restart

yjit_enabled = defined?(RubyVM::YJIT) ? RubyVM::YJIT.enabled? : false
puts("RubyVM::YJIT enabled: #{yjit_enabled}")
