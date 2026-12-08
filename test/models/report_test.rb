require 'test_helper'

class ReportTest < ActiveSupport::TestCase
  def stats = Report.new.member_stats.index_by(&:login)

  test 'member stats count each status and only attended counts as attended' do
    assert_equal 1, stats['other'].attended_count
    assert_equal 0, stats['member'].attended_count # no_show and registered do not count
    assert_equal 1, stats['member'].no_show_count
  end

  test 'leader filter limits events and the participations counted' do
    events(:past).update!(leader_ids: [ users(:manager).id ])
    report = Report.new(leader_ids: [ users(:manager).id ])
    assert_equal [ events(:past).id ], report.event_stats.map(&:id)
    assert_equal 1, report.member_stats.index_by(&:login)['other'].attended_count
    assert_empty Report.new(leader_ids: [ users(:member).id ]).event_stats
  end

  test 'attendance rate ignores cancelled and registered entries' do
    assert_equal 1.0, stats['other'].attendance_rate
    assert_equal 0.0, stats['member'].attendance_rate
    assert_equal 1, stats['guest'].cancelled_count
    assert_nil stats['guest'].attendance_rate
  end

  test 'last attended event per member is the most recent one' do
    assert_equal events(:past).id, stats['other'].last_event_id
    assert_nil stats['member'].last_event_id
    older = Event.create!(name: 'Older', starts_at: 90.days.ago, event_type: event_types(:camp), status: 'published')
    EventParticipation.create!(event: older, user: users(:other_member), status: 'attended')
    assert_equal events(:past).id, stats['other'].last_event_id
    assert_equal 2, stats['other'].attended_count
  end

  test 'members with no participations still appear with zeros' do
    assert_equal 0, stats['manager'].attended_count
  end

  test 'date range, type, label and member filters' do
    assert_equal 1, Report.new(from: 40.days.ago.to_date.iso8601, to: 20.days.ago.to_date.iso8601).participations.attended.count
    assert_equal 0, Report.new(from: 10.days.ago.to_date.iso8601).participations.attended.count
    assert_equal 0, Report.new(event_type_ids: [ event_types(:camp).id ]).participations.count
    events(:past).labels << labels(:snow)
    assert_equal 2, Report.new(label_ids: [ labels(:snow).id ]).participations.count
    assert_equal 1, Report.new(user_ids: [ users(:member).id ], event_type_ids: [ event_types(:day_trip).id ],
                               to: Date.current.iso8601).participations.where(event: events(:past)).count
  end

  test 'draft events are excluded' do
    EventParticipation.create!(event: events(:draft), user: users(:member), status: 'attended')
    assert_not_includes Report.new.participations.map(&:event), events(:draft)
  end

  test 'invalid dates are ignored' do
    assert_nil Report.new(from: 'garbage').from
  end

  test 'csv has BOM, semicolons and neutralizes formulas' do
    csv = Report.csv(%w[A B], [ [ '=HYPERLINK(x)', 'ok;semi' ] ])
    assert csv.start_with?("\uFEFF")
    assert_includes csv, "'=HYPERLINK(x);\"ok;semi\""
  end
end
