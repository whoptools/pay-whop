threads 2, 5
bind "tcp://0.0.0.0:#{ENV.fetch("PORT", 3001)}"

if ENV["RAILS_ENV"] == "production"
  plugin :solid_queue
  solid_queue_mode :async
end
