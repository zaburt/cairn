require 'test_helper'

class BroadcastsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include PushTestHelper

  def params_for(**overrides)
    { broadcast: { title: 'Bus moved', body: 'Meet at 07:30', url: '/events/1', user_ids: [ users(:member).id ] }.merge(overrides) }
  end

  test 'only root can open or use it' do
    [ :manager, :member ].each do |role|
      sign_in_as users(role)
      get broadcasts_path
      assert_redirected_to root_path
      post broadcasts_path, params: params_for
      assert_redirected_to root_path
      delete session_path
    end
  end

  test 'root sends exactly what was written to the chosen members only, and it is kept as history' do
    add_device(users(:member))
    add_device(users(:other_member))
    sign_in_as users(:root)
    with_fake_push do |sent|
      perform_enqueued_jobs { post broadcasts_path, params: params_for }
      assert_redirected_to broadcasts_path
      assert_equal [ 'https://push.example/member' ], sent.pluck(:endpoint)
      assert_equal({ 'title' => 'Bus moved', 'body' => 'Meet at 07:30', 'url' => '/events/1' }, sent.first[:message])
    end
    broadcast = Broadcast.last
    assert broadcast.sent?
    assert_equal [ 1, 1 ], [ broadcast.recipient_count, broadcast.device_count ]
    get broadcasts_path
    assert_select 'b', 'Bus moved'
    get new_broadcast_path
    assert_response :success
  end

  test 'everyone skips inactive members and ignores their switches' do
    add_device(users(:member))
    add_device(users(:inactive))
    NotificationPreference.create!(user: users(:member), kind: 'event_published', enabled: false)
    sign_in_as users(:root)
    with_fake_push do |sent|
      perform_enqueued_jobs { post broadcasts_path, params: params_for(everyone: '1', user_ids: []) }
      assert_equal [ 'https://push.example/member' ], sent.pluck(:endpoint)
    end
  end

  test 'choosing nobody sends to everyone' do
    add_device(users(:member))
    add_device(users(:inactive))
    sign_in_as users(:root)
    with_fake_push do |sent|
      perform_enqueued_jobs { post broadcasts_path, params: params_for(user_ids: []) }
      assert_equal [ 'https://push.example/member' ], sent.pluck(:endpoint)
    end
    assert Broadcast.last.everyone?
  end

  test 'a single chosen device gets it and the same member\'s other devices do not' do
    phone = users(:member).push_subscriptions.create!(endpoint: 'https://push.example/phone', p256dh: 'p', auth: 'a')
    users(:member).push_subscriptions.create!(endpoint: 'https://push.example/laptop', p256dh: 'p', auth: 'a')
    add_device(users(:inactive))
    sign_in_as users(:root)
    get new_broadcast_path
    assert_select 'select[name="broadcast[subscription_ids][]"] option', 2
    with_fake_push do |sent|
      perform_enqueued_jobs { post broadcasts_path, params: params_for(user_ids: [], subscription_ids: [ phone.id ]) }
      assert_equal [ 'https://push.example/phone' ], sent.pluck(:endpoint)
    end
    assert_equal [ 1, 1 ], [ Broadcast.last.recipient_count, Broadcast.last.device_count ]
    get broadcasts_path
    assert_response :success
  end

  test 'a scheduled one waits, can be cancelled and then never sends' do
    add_device(users(:member))
    sign_in_as users(:root)
    with_fake_push do |sent|
      time = 2.days.from_now.change(sec: 0)
      assert_enqueued_with(job: BroadcastJob, at: time) do
        post broadcasts_path, params: params_for(scheduled_for: time.strftime('%Y-%m-%dT%H:%M'))
      end
      broadcast = Broadcast.last
      assert broadcast.scheduled?
      patch cancel_broadcast_path(broadcast)
      assert broadcast.reload.cancelled?
      BroadcastJob.perform_now(broadcast.id)
      assert_empty sent
    end
  end

  test 'a broadcast is delivered only once' do
    add_device(users(:member))
    broadcast = Broadcast.create!(sender: users(:root), title: 'T', body: 'B', user_ids: [ users(:member).id ])
    with_fake_push do |sent|
      2.times { BroadcastJob.perform_now(broadcast.id) }
      assert_equal 1, sent.size
    end
  end

  test 'rejects links to other sites, empty text and the past' do
    sign_in_as users(:root)
    with_fake_push do
      [ { url: 'https://evil.example' }, { url: '//evil.example' }, { title: '' },
        { scheduled_for: 1.day.ago.strftime('%Y-%m-%dT%H:%M') } ].each do |override|
        assert_no_enqueued_jobs { post broadcasts_path, params: params_for(**override) }
        assert_response :unprocessable_content
      end
    end
  end
end
