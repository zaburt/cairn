require 'test_helper'

class EventTest < ActiveSupport::TestCase
  test 'upcoming and past scopes' do
    assert_includes Event.upcoming, events(:upcoming)
    assert_not_includes Event.upcoming, events(:past)
    assert_includes Event.past, events(:past)
    assert_equal events(:upcoming), Event.upcoming.first
  end

  test 'multi-day event stays upcoming until it ends' do
    events(:past).update!(ends_at: 1.day.from_now)
    assert_includes Event.upcoming, events(:past)
  end

  test 'registration deadline defaults to the start and follows it while untouched' do
    e = Event.create!(name: 'X', event_type: event_types(:day_trip), starts_at: 3.days.from_now.change(usec: 0))
    assert_equal e.starts_at, e.registration_deadline
    e.update!(starts_at: e.starts_at + 1.day)
    assert_equal e.starts_at, e.registration_deadline

    custom = e.starts_at - 2.hours
    e.update!(registration_deadline: custom)
    e.update!(starts_at: e.starts_at + 1.day)
    assert_equal custom, e.registration_deadline
  end

  test 'stops_text keeps existing stops by name, adds new ones and drops removed ones' do
    e = events(:upcoming)
    e.update!(stops_text: "Kızılay\nBatıkent\n\n Kızılay ")
    assert_equal %w[Kızılay Batıkent], e.reload.stops.map(&:name)
    kizilay = e.stops.first
    e.update!(stops_text: "Batıkent\nÇayyolu")
    assert_equal %w[Batıkent Çayyolu], e.reload.stops.map(&:name)
    assert_not EventStop.exists?(kizilay.id)
  end

  test 'completed is derived from a published event being over' do
    assert_equal 'completed', events(:past).display_status
    assert_equal 'published', events(:upcoming).display_status
    assert_equal 'cancelled', events(:cancelled).display_status
  end

  test 'ends_at and deadline must be sensible' do
    e = events(:upcoming)
    e.ends_at = e.starts_at - 1.hour
    assert_not e.valid?
    e.ends_at = nil
    e.registration_deadline = e.starts_at + 1.hour
    assert_not e.valid?
  end

  test 'label filtering any and all' do
    events(:upcoming).labels = [ labels(:beginner), labels(:snow) ]
    events(:past).labels = [ labels(:beginner) ]
    ids = [ labels(:beginner).id, labels(:snow).id ]
    assert_equal [ events(:past), events(:upcoming) ].map(&:id).sort, Event.with_labels(ids, 'any').pluck(:id).sort
    assert_equal [ events(:upcoming).id ], Event.with_labels(ids, 'all').pluck(:id)
    assert_equal Event.count, Event.with_labels([]).count
  end

  test 'registration open rules' do
    assert events(:upcoming).registration_open?
    assert_not events(:draft).registration_open?
    assert_not events(:cancelled).registration_open?
    assert_not events(:past).registration_open?
    events(:upcoming).registration_deadline = 1.hour.ago
    assert_not events(:upcoming).registration_open?
    events(:upcoming).registration_deadline = nil
    events(:upcoming).self_registration = false
    assert_not events(:upcoming).registration_open?
    assert events(:upcoming).before_deadline?
  end

  test 'self registration is off by default' do
    assert_not Event.new.self_registration?
  end

  test 'event type with events cannot be deleted' do
    assert_not event_types(:day_trip).destroy
    assert EventType.exists?(event_types(:day_trip).id)
  end

  test 'deleting a label keeps the events' do
    events(:upcoming).labels << labels(:snow)
    labels(:snow).destroy
    assert Event.exists?(events(:upcoming).id)
  end

  test 'label colors must be hex' do
    assert_not Label.new(name: 'x', color: 'red', background_color: '#ffffff').valid?
  end
end
