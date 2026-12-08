require 'test_helper'

class EventParticipationsControllerTest < ActionDispatch::IntegrationTest
  test 'member registers for an open event' do
    sign_in_as users(:other_member)
    assert_difference 'EventParticipation.count', 1 do
      post event_participations_path(events(:upcoming))
    end
    p = EventParticipation.find_by!(user: users(:other_member), event: events(:upcoming))
    assert p.registered?
    assert p.registered_at
  end

  test 'registering twice does not duplicate' do
    sign_in_as users(:member)
    assert_no_difference 'EventParticipation.count' do
      post event_participations_path(events(:upcoming))
    end
    assert_equal I18n.t('participations.already'), flash[:alert]
  end

  test 'member cannot register for someone else' do
    sign_in_as users(:other_member)
    post event_participations_path(events(:upcoming)), params: { user_id: users(:guest).id }
    assert EventParticipation.exists?(user: users(:other_member), event: events(:upcoming))
    assert_equal 'cancelled', participation(:guest_upcoming).status
  end

  test 'staff adds a brand new person who cannot sign in yet' do
    sign_in_as users(:manager)
    assert_difference [ 'User.count', 'EventParticipation.count' ], 1 do
      post person_event_participations_path(events(:upcoming)),
           params: { person: { name: 'Ayşe Yılmaz', phone: '0532 000 00 00', id_number: '' } }
    end
    user = User.find_by!(name: 'Ayşe Yılmaz')
    assert user.guest?
    assert_equal 'ayse-yilmaz', user.login
    assert_nil User.authenticate_login(user.login, '')
    assert EventParticipation.exists?(user: user, event: events(:upcoming))
  end

  test 'new person dialog takes optional fields and a boarding stop' do
    sign_in_as users(:manager)
    event = events(:upcoming)
    stop = add_stop(event, 'Ulus')
    assert_difference 'User.count', 1 do
      post person_event_participations_path(event),
           params: { person: { name: 'Kemal Aras', email: 'kemal@example.org', phone: '', membership_number: 'M77' }, stop_id: stop.id }
    end
    user = User.find_by!(name: 'Kemal Aras')
    assert_equal 'M77', user.membership_number
    assert_nil user.phone
    assert_equal stop, event.event_participations.find_by!(user: user).stop
  end

  test 'new person can be fully configured and otherwise gets defaults' do
    sign_in_as users(:manager)
    event = events(:upcoming)
    post person_event_participations_path(event), params: { person: { name: 'Plain Person' } }
    plain = User.find_by!(name: 'Plain Person')
    assert_equal 'guest', plain.role
    assert_equal users(:manager).locale, plain.locale
    assert plain.must_change_password?

    post person_event_participations_path(event),
         params: { person: { name: 'Full Person', login: 'fullp', role: 'member', locale: 'tr', theme: 'dark', time_format: '12h',
                             membership_started_on: '2024-02-03', license_number: 'L1', password: 'longenough1' } }
    full = User.find_by!(login: 'fullp')
    assert_equal %w[member tr dark 12h], [ full.role, full.locale, full.theme, full.time_format ]
    assert_equal Date.new(2024, 2, 3), full.membership_started_on
    assert full.authenticate('longenough1')

    post person_event_participations_path(event), params: { person: { name: 'Sneaky', role: 'root' } }
    assert_nil User.find_by(name: 'Sneaky')
  end

  test 'invalid new person creates nothing and members cannot use it' do
    sign_in_as users(:manager)
    assert_no_difference [ 'User.count', 'EventParticipation.count' ] do
      post person_event_participations_path(events(:upcoming)), params: { person: { name: 'Bad', id_number: '123' } }
    end
    assert flash[:alert].present?

    sign_in_as users(:member)
    assert_no_difference 'User.count' do
      post person_event_participations_path(events(:upcoming)), params: { person: { name: 'Nope' } }
    end
  end

  test 'member must pick one of the event stops when the event has stops' do
    stop = add_stop(events(:upcoming), 'Kızılay')
    other = add_stop(events(:past), 'Elsewhere')
    sign_in_as users(:other_member)
    assert_no_difference 'EventParticipation.count' do
      post event_participations_path(events(:upcoming))
      post event_participations_path(events(:upcoming)), params: { stop_id: other.id }
    end
    post event_participations_path(events(:upcoming)), params: { stop_id: stop.id }
    assert_equal stop, EventParticipation.find_by!(user: users(:other_member), event: events(:upcoming)).stop
  end

  test 'event page shows stop pickers to members and staff' do
    add_stop(events(:upcoming), 'Kızılay')
    events(:upcoming).update!(self_registration: true)
    sign_in_as users(:other_member)
    get event_path(events(:upcoming))
    assert_select 'select[name=stop_id] option', text: 'Kızılay'
    sign_in_as users(:manager)
    get event_path(events(:upcoming))
    assert_select 'select[name="event_participation[event_stop_id]"]'
    get edit_event_path(events(:upcoming))
    assert_select 'select[multiple][data-controller="picker"][name="event[stop_ids][]"] option[selected]', text: 'Kızılay'
  end

  test 'member changes own stop, staff can clear it' do
    a = add_stop(events(:upcoming), 'A')
    b = add_stop(events(:upcoming), 'B')
    p = event_participations(:member_upcoming)
    p.update!(stop: a)
    sign_in_as users(:member)
    patch stop_participation_path(p), params: { stop_id: b.id }
    assert_equal b, p.reload.stop
    patch stop_participation_path(p), params: { stop_id: '' }
    assert_equal b, p.reload.stop

    sign_in_as users(:manager)
    patch participation_path(p), params: { event_participation: { event_stop_id: '' } }
    assert_nil p.reload.stop
  end

  def participation(key) = event_participations(key).reload

  test 'registration closed after the deadline, past, draft and cancelled events' do
    sign_in_as users(:other_member)
    events(:upcoming).update!(registration_deadline: 1.hour.ago)
    [ :upcoming, :past, :cancelled ].each do |e|
      assert_no_difference 'EventParticipation.count' do
        post event_participations_path(events(e))
      end
    end
    post event_participations_path(events(:draft))
    assert_response :not_found
  end

  test 'self registration can be switched off per event' do
    events(:upcoming).update!(self_registration: false)
    sign_in_as users(:other_member)
    assert_no_difference 'EventParticipation.count' do
      post event_participations_path(events(:upcoming))
    end
    assert_equal I18n.t('participations.closed'), flash[:alert]
    get event_path(events(:upcoming))
    assert_select 'button', text: I18n.t('participations.register'), count: 0
    sign_out
    sign_in_as users(:manager)
    assert_difference 'EventParticipation.count', 1 do
      post event_participations_path(events(:upcoming)), params: { user_id: users(:other_member).id }
    end
  end

  test 'guest can register like a member' do
    events(:upcoming).update!(registration_deadline: nil)
    sign_in_as users(:guest)
    post event_participations_path(events(:upcoming))
    assert participation(:guest_upcoming).registered?
    assert_nil participation(:guest_upcoming).cancelled_at
    assert_nil participation(:guest_upcoming).cancellation_note
  end

  test 'member cancels before deadline with a note' do
    sign_in_as users(:member)
    post cancel_participation_path(event_participations(:member_upcoming)), params: { cancellation_note: 'Work' }
    p = participation(:member_upcoming)
    assert p.cancelled?
    assert p.cancelled_at
    assert_equal 'Work', p.cancellation_note
  end

  test 'member cannot cancel after the deadline but staff can' do
    events(:upcoming).update!(registration_deadline: 1.hour.ago)
    sign_in_as users(:member)
    post cancel_participation_path(event_participations(:member_upcoming))
    assert participation(:member_upcoming).registered?
    sign_out
    sign_in_as users(:manager)
    post cancel_participation_path(event_participations(:member_upcoming))
    assert participation(:member_upcoming).cancelled?
  end

  test "member cannot cancel someone else's participation" do
    sign_in_as users(:other_member)
    post cancel_participation_path(event_participations(:member_upcoming))
    assert participation(:member_upcoming).registered?
  end

  test 'member cannot change status or notes' do
    sign_in_as users(:member)
    patch participation_path(event_participations(:member_upcoming)), params: { event_participation: { status: 'attended', notes: 'x' } }
    assert participation(:member_upcoming).registered?
  end

  test 'manager sets attended and notes, and cancelled_at stays consistent' do
    sign_in_as users(:manager)
    patch participation_path(event_participations(:member_upcoming)), params: { event_participation: { status: 'attended', notes: 'Great' } }
    p = participation(:member_upcoming)
    assert p.attended?
    assert_equal 'Great', p.notes
    patch participation_path(p), params: { event_participation: { status: 'cancelled' } }
    assert participation(:member_upcoming).cancelled_at
    patch participation_path(p), params: { event_participation: { status: 'registered' } }
    assert_nil participation(:member_upcoming).cancelled_at
  end

  test 'manager adds a user at any time' do
    events(:upcoming).update!(registration_deadline: 1.hour.ago)
    sign_in_as users(:manager)
    assert_difference 'EventParticipation.count', 1 do
      post event_participations_path(events(:upcoming)), params: { user_id: users(:other_member).id }
    end
  end

  test 'bulk update changes only the selected participations of this event' do
    sign_in_as users(:manager)
    patch bulk_event_participations_path(events(:upcoming)), params: { ids: [ event_participations(:member_upcoming).id ], status: 'attended' }
    assert participation(:member_upcoming).attended?
    assert_not participation(:guest_upcoming).attended?
    patch bulk_event_participations_path(events(:upcoming)), params: { ids: [ event_participations(:member_upcoming).id ], status: 'bogus' }
    assert_equal I18n.t('participations.bulk_invalid'), flash[:alert]
  end

  test 'member cannot bulk update' do
    sign_in_as users(:member)
    patch bulk_event_participations_path(events(:upcoming)), params: { ids: [ event_participations(:member_upcoming).id ], status: 'attended' }
    assert participation(:member_upcoming).registered?
  end

  test 'candidate search lists only matching users not yet on the event' do
    sign_in_as users(:manager)
    get candidates_event_participations_path(events(:upcoming)), params: { q: 'Member' }
    assert_select 'li', text: /Mel Member/, count: 0
    assert_select 'li', text: /Otto Member/
    get candidates_event_participations_path(events(:upcoming)), params: { q: '' }
    assert_select 'li', 0
    sign_in_as users(:member)
    get candidates_event_participations_path(events(:upcoming)), params: { q: 'a' }
    assert_response :redirect
  end

  test 'inline row update from a turbo frame leaves no flash' do
    sign_in_as users(:manager)
    patch participation_path(event_participations(:member_upcoming)), params: { event_participation: { status: 'attended' } },
                                                                      headers: { 'Turbo-Frame' => 'x' }
    assert participation(:member_upcoming).attended?
    assert_nil flash[:notice]
  end

  test 'event page: members see names without notes, staff see notes' do
    sign_in_as users(:member)
    get event_path(events(:upcoming))
    assert_select 'li', text: /Mel Member/
    assert_no_match(/Brings a friend/, response.body)
    assert_no_match(/Gus Guest/, response.body)
    sign_out
    sign_in_as users(:manager)
    get event_path(events(:upcoming))
    assert_select "input[value='Brings a friend']"
    assert_select 'li', text: /Gus Guest/
  end

  test 'guest does not see the participants list' do
    sign_in_as users(:guest)
    get event_path(events(:upcoming))
    assert_response :success
    assert_select 'h2', text: 'Participants', count: 0
  end

  test 'my events lists own history only' do
    sign_in_as users(:member)
    get my_events_path
    assert_response :success
    assert_select 'a.event-row .event-name', text: 'Upcoming Hike'
    assert_select 'a.event-row .event-name', text: 'Old Hike'
    sign_out
    sign_in_as users(:other_member)
    get my_events_path
    assert_select 'a.event-row .event-name', text: 'Upcoming Hike', count: 0
  end
end
