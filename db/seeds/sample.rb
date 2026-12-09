load Rails.root.join('db/seeds/event_types.rb')

admin = User.find_by_login('doruk') || User.where(role: 'root').first

labels = {
  'Beginner' => [ '#14361c', '#cfe9d3' ],
  'Camping' => [ '#5a2d00', '#ffd9a8' ],
  'Climbing' => [ '#ffffff', '#2b2b2b' ],
  'Snow' => [ '#123a5e', '#d6e8f7' ]
}.to_h do |name, (color, bg)|
  [ name, Label.find_or_create_by!(name: name) do |l|
    l.color = color
    l.background_color = bg
    l.user = admin
  end ]
end

types = EventType.all.index_by(&:name)
now = Time.current.change(min: 0)

[
  { name: 'Kızılcahamam Day Hike', type: 'Day trip', starts_at: now - 40.days, status: 'published', labels: %w[Beginner] },
  { name: 'Ilgaz Winter Climb', type: 'Outside Ankara', starts_at: now - 12.days, ends_at: now - 10.days, status: 'published', labels: %w[Climbing Snow Camping] },
  { name: 'Gezginler Talk: Alpine Basics', type: 'Talk', starts_at: now - 3.days, status: 'published', labels: %w[Beginner] },
  { name: 'Çamlıdere Trail Walk', type: 'Day trip', starts_at: now + 6.days, status: 'published', labels: %w[Beginner], deadline: now + 4.days },
  { name: 'Aladağlar Camp', type: 'Outside Ankara', starts_at: now + 20.days, ends_at: now + 23.days, status: 'published', labels: %w[Camping Climbing], deadline: now + 15.days },
  { name: 'Spring Trek (draft)', type: 'Day trip', starts_at: now + 45.days, status: 'draft', labels: [] },
  { name: 'Cancelled Weather Hike', type: 'Day trip', starts_at: now + 9.days, status: 'cancelled', labels: %w[Snow] },
  { name: 'Beypazarı Autumn Walk', type: 'Day trip', starts_at: now - 150.days, status: 'published', labels: %w[Beginner] },
  { name: 'Köroğlu Weekend Camp', type: 'Outside Ankara', starts_at: now - 120.days, ends_at: now - 118.days, status: 'published', labels: %w[Camping] },
  { name: 'Gezginler Talk: Trail Navigation', type: 'Talk', starts_at: now - 100.days, status: 'published', labels: %w[Beginner] },
  { name: 'Soğuksu Forest Loop', type: 'Day trip', starts_at: now - 85.days, status: 'published', labels: %w[Beginner] },
  { name: 'Erciyes Summit Attempt', type: 'Outside Ankara', starts_at: now - 70.days, ends_at: now - 68.days, status: 'published', labels: %w[Climbing Snow] },
  { name: 'Eymir Lake Sunrise Walk', type: 'Day trip', starts_at: now - 55.days, status: 'published', labels: %w[Beginner] },
  { name: 'Gezginler Talk: First Aid on the Trail', type: 'Talk', starts_at: now - 25.days, status: 'published', labels: %w[Beginner] },
  { name: 'Seben Lakes Day Hike', type: 'Day trip', starts_at: now + 13.days, status: 'published', labels: %w[Beginner], deadline: now + 10.days },
  { name: 'Uludağ Snow Weekend', type: 'Outside Ankara', starts_at: now + 28.days, ends_at: now + 30.days, status: 'published', labels: %w[Snow Camping], deadline: now + 21.days },
  { name: 'Gezginler Talk: Winter Gear', type: 'Talk', starts_at: now + 17.days, status: 'published', labels: %w[Snow], deadline: now + 16.days },
  { name: 'Kapadokya Trek', type: 'Outside Ankara', starts_at: now + 60.days, ends_at: now + 63.days, status: 'published', labels: %w[Camping], deadline: now + 50.days },
  { name: 'Beginners Night Hike', type: 'Day trip', starts_at: now + 35.days, status: 'published', labels: %w[Beginner], deadline: now + 33.days },
  { name: 'Munzur Expedition (draft)', type: 'Outside Ankara', starts_at: now + 90.days, ends_at: now + 95.days, status: 'draft', labels: %w[Camping Climbing] }
].each do |attrs|
  Event.find_or_create_by!(name: attrs[:name]) do |e|
    e.event_type = types.fetch(attrs[:type])
    e.starts_at = attrs[:starts_at]
    e.ends_at = attrs[:ends_at]
    e.status = attrs[:status]
    e.registration_deadline = attrs[:deadline]
    e.self_registration = attrs[:deadline].present?
    e.created_by = admin
    e.labels = attrs[:labels].map { |n| labels.fetch(n) }
    e.announcement = '<div>Sample event. Meet at the usual place, bring water and good boots.</div>'
  end
end

stops = %w[Kızılay Batıkent Ulus Çayyolu Eryaman Tunalı].map { |name| Stop.find_or_create_by!(name: name) }

# Valid-format Turkish ID numbers (fake): d10 and d11 are computed from the first nine digits.
def fake_tckn(seed)
  d = (100_000_000 + (seed * 7_919)).digits.reverse.first(9)
  d10 = (((d[0] + d[2] + d[4] + d[6] + d[8]) * 7) - (d[1] + d[3] + d[5] + d[7])) % 10
  (d + [ d10, (d.sum + d10) % 10 ]).join
end

people = [
  [ 'ayse.demir', 'Ayşe Demir', 'member' ], [ 'mehmet.kaya', 'Mehmet Kaya', 'member' ],
  [ 'elif.yilmaz', 'Elif Yılmaz', 'member' ], [ 'can.ozturk', 'Can Öztürk', 'member' ],
  [ 'zeynep.arslan', 'Zeynep Arslan', 'member' ], [ 'burak.celik', 'Burak Çelik', 'member' ],
  [ 'selin.sahin', 'Selin Şahin', 'member' ], [ 'emre.aydin', 'Emre Aydın', 'member' ],
  [ 'deniz.koc', 'Deniz Koç', 'manager' ], [ 'gizem.polat', 'Gizem Polat', 'guest' ],
  [ 'tolga.erdem', 'Tolga Erdem', 'guest' ]
].each_with_index.map do |(login, name, role), i|
  User.find_by_login(login) || User.create!(
    login: login, name: name, role: role, locale: 'tr', password: 'password',
    phone: "55#{format('%08d', 10_000_000 + (i * 1_234_567))}", id_number: fake_tckn(i + 1),
    membership_number: "M#{format('%04d', i + 1)}"
  )
end

statuses_for = lambda do |event, i|
  if event.cancelled? || event.draft?
    nil
  elsif event.past?
    %w[attended attended attended no_show cancelled][i % 5]
  else
    %w[registered registered registered cancelled][i % 4]
  end
end

Event.find_each do |event|
  people.each_with_index do |user, i|
    next if (i + event.id) % 3 == 0

    status = statuses_for.call(event, i)
    next unless status

    EventParticipation.find_or_create_by!(event: event, user: user) do |p|
      p.status = status
      p.registered_at = event.starts_at - 10.days
      p.cancelled_at = event.starts_at - 3.days if status == 'cancelled'
      p.cancellation_note = 'Schedule conflict' if status == 'cancelled'
      p.notes = 'Brings a friend' if i == 2 && status != 'cancelled'
    end
  end
end

# Boarding stops and event leaders for the upcoming and recent published events.
leaders = [ User.find_by_login('deniz.koc'), admin ].compact.uniq
Event.where(status: 'published').find_each do |event|
  event.stops = stops.first(3 + (event.id % 3)) if event.event_stops.empty?
  event.leaders = leaders if event.event_leaders.empty?
end

# Yearly membership dues rates.
{ 2024 => 600, 2025 => 750, Date.current.year => 900 }.each do |year, amount|
  DuesRate.find_or_create_by!(year: year) { |r| r.amount = amount }
end
