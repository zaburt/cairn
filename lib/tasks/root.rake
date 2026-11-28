namespace :cairn do
  desc "Create a root user: USERNAME=x NAME='Full Name' [EMAIL=x] PASSWORD=temporary"
  task create_root: :environment do
    user = User.create!(
      username: ENV.fetch('USERNAME'),
      name: ENV.fetch('NAME'),
      email: ENV['EMAIL'].presence,
      password: ENV.fetch('PASSWORD'),
      role: 'root',
      locale: ENV.fetch('LOCALE', 'tr'),
      must_change_password: true
    )
    puts "Created root user #{user.username}; the password must be changed at first login"
  end
end
