require 'test_helper'

class EventsControllerTest < ActionDispatch::IntegrationTest
  test 'requires sign in' do
    get events_path
    assert_redirected_to new_session_url
  end

  test "layout carries the user's theme choice" do
    sign_in_as users(:member)
    get events_path
    assert_select 'html[data-theme]', count: 0
    users(:member).update!(theme: 'dark')
    get events_path
    assert_select 'html[data-theme=dark]'
  end

  test 'only root sees the app version' do
    sign_in_as users(:member)
    get events_path
    assert_select '.app-version', count: 0
    delete session_path
    sign_in_as users(:root)
    get events_path
    assert_select '.app-version', text: /\A\d+\.\d+\.\d+/
  end

  test 'member sees published and cancelled but not drafts' do
    sign_in_as users(:member)
    get events_path
    assert_response :success
    assert_select 'a.card', text: /Upcoming Hike/
    assert_select 'a.card', text: /Secret Draft/, count: 0
    get event_path(events(:draft))
    assert_redirected_to root_url
    get event_path(events(:cancelled))
    assert_response :success
  end

  test 'manager sees drafts' do
    sign_in_as users(:manager)
    get new_event_path
    assert_response :success
    get events_path
    assert_select 'a.card', text: /Secret Draft/
  end

  test 'past tab and filters' do
    sign_in_as users(:member)
    get events_path, params: { tab: 'past' }
    assert_select 'a.card', text: /Old Hike/
    assert_select 'a.card', text: /Upcoming Hike/, count: 0
    get events_path, params: { event_type_id: [ event_types(:camp).id, event_types(:day_trip).id ] }
    assert_response :success
    get events_path, params: { event_type_id: event_types(:camp).id }
    assert_select 'a.card', count: 0
    get events_path, params: { q: 'upcom' }
    assert_select 'a.card', text: /Upcoming Hike/
  end

  test 'manager sets stops and leaders and the event page lists the leaders' do
    sign_in_as users(:manager)
    stop = Stop.create!(name: 'Kızılay')
    patch event_path(events(:upcoming)), params: { event: { stop_ids: [ '', stop.id ], leader_ids: [ '', users(:member).id, users(:manager).id ] } }
    assert_equal [ stop ], events(:upcoming).reload.stops.to_a
    assert_equal 2, events(:upcoming).leaders.count
    get event_path(events(:upcoming))
    assert_select 'p', text: /#{users(:member).name}/
  end

  test 'manager creates an event with labels and announcement' do
    sign_in_as users(:manager)
    assert_difference 'Event.count', 1 do
      post events_path, params: { event: { name: 'New Hike', starts_at: 10.days.from_now, event_type_id: event_types(:day_trip).id,
                                           status: 'published', label_ids: [ '', labels(:snow).id ], announcement: '<div>Hello</div>' } }
    end
    event = Event.find_by!(name: 'New Hike')
    assert_equal [ labels(:snow) ], event.labels.to_a
    assert_equal users(:manager), event.created_by
    assert_includes event.announcement.to_plain_text, 'Hello'
  end

  test 'member cannot create events' do
    sign_in_as users(:member)
    assert_no_difference 'Event.count' do
      post events_path, params: { event: { name: 'X', starts_at: 1.day.from_now, event_type_id: event_types(:day_trip).id } }
    end
  end

  test 'only root deletes events' do
    sign_in_as users(:manager)
    assert_no_difference 'Event.count' do
      delete event_path(events(:past))
    end
    sign_out
    sign_in_as users(:root)
    assert_difference 'Event.count', -1 do
      delete event_path(events(:past))
    end
  end
end
