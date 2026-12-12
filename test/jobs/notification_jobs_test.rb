require 'test_helper'

class NotificationJobsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include PushTestHelper

  setup do
    @member = users(:member)
    @other = users(:other_member)
    @event = events(:upcoming)
    [ @member, @other ].each { |user| add_device(user) }
  end

  test 'publishing queues a job, a draft or past event does not' do
    assert_enqueued_with(job: EventNotificationJob, args: [ events(:draft).id, 'event_published' ]) do
      events(:draft).update!(status: 'published')
    end
    assert_no_enqueued_jobs { events(:draft).update!(name: 'Renamed') }
  end

  test 'a new event goes to every member with a device, once' do
    with_fake_push do |sent|
      2.times { EventNotificationJob.perform_now(@event.id, 'event_published') }
      assert_equal %w[https://push.example/member https://push.example/other], sent.pluck(:endpoint).sort
      assert_equal 'New event', sent.first[:message]['title']
    end
  end

  test 'past events never notify' do
    with_fake_push do |sent|
      EventNotificationJob.perform_now(events(:past).id, 'event_published')
      assert_empty sent
    end
  end

  test 'cancellation and time changes only reach joined members, in their language' do
    @member.update!(locale: 'tr')
    @event.update_columns(status: 'cancelled')
    with_fake_push do |sent|
      EventNotificationJob.perform_now(@event.id, 'event_cancelled')
      assert_equal [ 'https://push.example/member' ], sent.pluck(:endpoint)
      assert_equal 'Etkinlik iptal edildi', sent.first[:message]['title']
      assert_equal "/events/#{@event.id}", sent.first[:message]['url']
    end
  end

  test 'a time change is queued with a delay and only once per state' do
    assert_enqueued_with(job: EventNotificationJob, args: [ @event.id, 'event_changed', 'time' ]) do
      @event.update!(starts_at: @event.starts_at + 1.hour)
    end
    with_fake_push do |sent|
      2.times { EventNotificationJob.perform_now(@event.id, 'event_changed', 'time') }
      assert_equal 1, sent.size
    end
  end

  test 'stops added to a brand new event are not a change' do
    event = Event.create!(name: 'Fresh', starts_at: 3.days.from_now, event_type: event_types(:day_trip), status: 'published')
    add_stop(event, 'Kadıköy')
    with_fake_push do |sent|
      EventNotificationJob.perform_now(event.id, 'event_changed', 'stops')
      assert_empty sent
    end
  end

  test 'deadline reminder goes to members who have not joined, two days before' do
    @event.update_columns(registration_deadline: Date.current.in_time_zone + 2.days + 18.hours)
    with_fake_push do |sent|
      2.times { DeadlineReminderJob.perform_now }
      assert_equal [ 'https://push.example/other' ], sent.pluck(:endpoint)
    end
  end

  test 'dues reminder includes the amount and is sent once a month' do
    @member.update!(membership_started_on: nil)
    @member.dues_entries.create!(kind: 'debt', amount: 250, note: 'Opening balance')
    with_fake_push do |sent|
      2.times { DuesReminderJob.perform_now }
      assert_equal 1, sent.size
      assert_includes sent.first[:message]['body'], '250.00 TL'
    end
  end

  test 'a paid-up member gets no dues reminder' do
    @member.update!(membership_started_on: nil)
    with_fake_push do |sent|
      DuesReminderJob.perform_now
      assert_empty sent
    end
  end
end
