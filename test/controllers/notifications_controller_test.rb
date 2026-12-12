require 'test_helper'

class NotificationsControllerTest < ActionDispatch::IntegrationTest
  include PushTestHelper

  setup { sign_in_as users(:member) }

  test 'settings page renders' do
    get notifications_path
    assert_response :success
  end

  test 'saving preferences stores on and off per kind' do
    patch notifications_path, params: { kinds: %w[event_published dues_reminder] }
    assert_redirected_to notifications_path
    member = users(:member)
    assert NotificationPreference.enabled?(member, 'event_published')
    assert_not NotificationPreference.enabled?(member, 'event_cancelled')
  end

  test 'registering the same device twice keeps one row and moves it to the current user' do
    params = { endpoint: 'https://push.example/x', p256dh: 'p', auth: 'a' }
    post push_subscriptions_path, params: params, as: :json
    assert_response :success
    delete session_path
    sign_in_as users(:manager)
    post push_subscriptions_path, params: params, as: :json
    assert_equal 1, PushSubscription.where(endpoint: params[:endpoint]).count
    assert_equal users(:manager), PushSubscription.find_by(endpoint: params[:endpoint]).user
  end

  test 'a user cannot remove someone else\'s device' do
    other = users(:manager).push_subscriptions.create!(endpoint: 'https://push.example/y', p256dh: 'p', auth: 'a')
    delete push_subscription_path(other)
    assert_response :not_found
    assert PushSubscription.exists?(other.id)
  end

  test 'removing own device' do
    mine = users(:member).push_subscriptions.create!(endpoint: 'https://push.example/z', p256dh: 'p', auth: 'a')
    delete push_subscription_path(mine)
    assert_redirected_to notifications_path
    assert_not PushSubscription.exists?(mine.id)
  end

  test 'test button pushes to the member\'s own devices only' do
    add_device(users(:member))
    add_device(users(:manager))
    with_fake_push do |sent|
      post send_test_notifications_path
      assert_redirected_to notifications_path
      assert_equal [ 'https://push.example/member' ], sent.pluck(:endpoint)
    end
  end

  test 'test button without VAPID keys explains instead of failing' do
    post send_test_notifications_path
    assert_redirected_to notifications_path
    assert flash[:alert].present?
  end
end
