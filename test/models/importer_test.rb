require 'test_helper'

class ImporterTest < ActiveSupport::TestCase
  def import(kind, csv, dry_run: false)
    Importer.new(kind, csv, creator: users(:root), dry_run: dry_run).call
  end

  test 'imports users with generated passwords and both separators' do
    result = import('users', "name;login;email;role\nAyşe Demir;ayse;ayse@example.org;member\nBurak Çelik;;;guest\n")
    assert result.ok?
    assert_equal 2, result.created
    ayse = User.find_by!(login: 'ayse')
    assert ayse.must_change_password?
    assert_equal 2, result.passwords.size
    assert User.find_by!(login: 'burak-celik').guest?
    assert import('users', "name,login\nZeynep,zeynep\n").ok?
  end

  test 'a bad row rolls the whole file back and reports its line' do
    assert_no_difference 'User.count' do
      result = import('users', "name,login\nGood One,goodone\nDup,#{users(:member).login}\n")
      assert_not result.ok?
      assert_equal [ 3 ], result.errors.map(&:first)
      assert_empty result.passwords
    end
  end

  test 'dry run saves nothing' do
    assert_no_difference 'User.count' do
      assert import('users', "name,login\nPreview,preview\n", dry_run: true).ok?
    end
  end

  test 'imports events with labels, stops and leaders, creating missing ones' do
    csv = "name;starts_at;ends_at;type;status;labels;stops;leaders;self_registration\n" \
          "Winter Camp;19/12/2027 09:00;21.12.2027;New Type;published;Beginner|Fresh;Kızılay|Batıkent;#{users(:manager).login};yes\n"
    result = import('events', csv)
    assert result.ok?, result.errors.inspect
    event = Event.find_by!(name: 'Winter Camp')
    assert_equal 'New Type', event.event_type.name
    assert_equal %w[Beginner Fresh], event.labels.map(&:name).sort
    assert_equal %w[Batıkent Kızılay], event.stop_options.map(&:name)
    assert_equal [ users(:manager) ], event.leaders.to_a
    assert event.self_registration?
    assert_equal Time.zone.local(2027, 12, 19, 9), event.starts_at
  end

  test 'event rows with unknown leaders or bad dates are rejected' do
    assert_no_difference [ 'Event.count', 'EventType.count' ] do
      result = import('events', "name,starts_at,type,leaders\nA,2027-01-01,Fresh,nobody\nB,not a date,Fresh,\n")
      assert_equal [ 2, 3 ], result.errors.map(&:first)
    end
  end

  test 'imports xlsx files with numeric and date cells' do
    result = import('users', file_fixture('import_users.xlsx').binread)
    assert result.ok?, result.errors.inspect
    user = User.find_by!(login: 'xlsxk')
    assert_equal '5551234567', user.phone
    assert_equal Date.new(2024, 1, 15), user.membership_started_on
  end

  test 'rejects corrupt xlsx files' do
    assert_raises(Importer::InvalidFile) { Importer.new('users', 'PK not a zip', creator: users(:root)) }
  end

  test 'rejects files that are too big or not csv text' do
    assert_raises(Importer::InvalidFile) { Importer.new('users', "\xFF\xFE", creator: users(:root)) }
    assert_raises(Importer::InvalidFile) { Importer.new('nope', 'a', creator: users(:root)) }
  end

  test 'hike report creates the event, people, stops, attendance and member fees' do
    result = import('report', file_fixture('hike_report.xlsx').binread)
    assert result.ok?, result.errors.inspect
    event = Event.find_by!(name: 'Test Göleti Yürüyüşü')
    assert_equal 380, event.distance
    assert_equal [ users(:manager) ], event.leaders.to_a
    assert_equal %w[attended attended attended], event.event_participations.pluck(:status)
    assert_equal %w[CAYYOLU KIZILAY].sort, event.stops.map { |s| I18n.transliterate(s.name).upcase.split.first }.sort
    lale = User.find_by!(name: 'Lale Üye')
    assert lale.member?
    assert User.find_by!(name: 'Gül Misafir').guest?
    assert_equal [ 250 ], lale.dues_entries.map(&:amount)
    assert_equal 0, User.find_by!(name: 'Gül Misafir').dues_entries.count
    assert event.participants.include?(users(:member))
    assert_equal 2, result.passwords.size
  end

  test 'importing the same hike report twice changes nothing' do
    import('report', file_fixture('hike_report.xlsx').binread)
    assert_no_difference [ 'User.count', 'Event.count', 'EventParticipation.count', 'DuesEntry.count', 'Stop.count' ] do
      assert import('report', file_fixture('hike_report.xlsx').binread).ok?
    end
  end

  test 'a hike report without event details needs a chosen event' do
    csv = "Yürüyüşe Katılanlar;;Durak;Cep No;T.C. No\n1;Ece Kaya;;;\n"
    assert_raises(Importer::InvalidFile) { import('report', csv) }
    event = events(:upcoming)
    result = Importer.new('report', csv, creator: users(:root), dry_run: false, event_id: event.id).call
    assert result.ok?
    assert_equal 'registered', event.event_participations.joins(:user).find_by(users: { name: 'Ece Kaya' }).status
  end

  test 'a hike report row whose name matches but whose ID differs is a conflict' do
    users(:member).update!(id_number: '10000000146')
    csv = "Yürüyüşe Katılanlar;;T.C. No\n1;#{users(:member).name};11111111110\n"
    result = Importer.new('report', csv, creator: users(:root), dry_run: true, event_id: events(:upcoming).id).call
    assert_not result.ok?
  end
end
