PEOPLE = [
  { username: 'onur', name: 'Onur Küçük' },
  { username: 'doruk', name: 'Doruk Fişek' }
].freeze

ROLE_SUFFIXES = %w[manager member guest].freeze

PEOPLE.each do |person|
  accounts = [ { username: person[:username], role: 'root', name: person[:name] } ] +
             ROLE_SUFFIXES.map do |role|
               { username: "#{person[:username]}.#{role}", role: role, name: "#{person[:name]} (#{role})" }
             end

  accounts.each do |account|
    next if User.find_by_login(account[:username])

    raise 'Refusing to seed users with the development password in production' if Rails.env.production?

    User.create!(account.merge(email: "#{account[:username]}@does.not.exist", locale: 'tr', password: 'password'))
    puts "Seeded #{account[:role]} #{account[:username]}"
  end
end
