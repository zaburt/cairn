namespace :push do
  desc 'Print a new VAPID key pair (put them in the cairn-secrets Secret, never in the repo)'
  task keys: :environment do
    keys = WebPush.generate_key
    puts "VAPID_PUBLIC_KEY=#{keys.public_key}"
    puts "VAPID_PRIVATE_KEY=#{keys.private_key}"
  end

  desc 'Show VAPID configuration and registered devices'
  task status: :environment do
    puts "VAPID configured: #{PushNotifier.configured? ? 'yes' : 'NO (set VAPID_PUBLIC_KEY / VAPID_PRIVATE_KEY)'}"
    puts "Subject: #{Rails.application.config.x.vapid[:subject]}"
    PushSubscription.includes(:user).order(:user_id, :id).each do |s|
      puts "  #{s.user.login}: ##{s.id} #{s.user_agent.to_s[0, 60]} last used #{s.last_used_at || 'never'}"
    end
    puts "Devices: #{PushSubscription.count}"
  end

  desc "Send a test push: LOGIN=x [TITLE=..] [BODY=..] [URL=/events] (ignores the user's preferences)"
  task test: :environment do
    user = User.find_by!(login: ENV.fetch('LOGIN'))
    sent = PushNotifier.deliver(
      user,
      kind: 'test',
      title: ENV.fetch('TITLE', 'Baba'),
      body: ENV.fetch('BODY', "Test notification #{Time.current.strftime('%H:%M:%S')}"),
      url: ENV.fetch('URL', '/events'),
      force: true
    )
    puts "#{user.login}: sent to #{sent} of #{user.push_subscriptions.count} device(s)"
  end
end
