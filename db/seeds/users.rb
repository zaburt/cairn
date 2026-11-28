PEOPLE = [
  { login: 'onur', name: 'Onur Küçük' },
  { login: 'doruk', name: 'Doruk Fişek' }
].freeze

ROLE_SUFFIXES = %w[manager member guest].freeze

PEOPLE.each do |person|
  accounts = [ { login: person[:login], role: 'root', name: person[:name] } ] +
             ROLE_SUFFIXES.map do |role|
               { login: "#{person[:login]}.#{role}", role: role, name: "#{person[:name]} (#{role})" }
             end

  accounts.each do |account|
    next if User.find_by_login(account[:login])

    raise 'Refusing to seed users with the development password in production' if Rails.env.production?

    User.create!(account.merge(email: "#{account[:login]}@does.not.exist", locale: 'tr', password: 'password'))
    puts "Seeded #{account[:role]} #{account[:login]}"
  end
end
