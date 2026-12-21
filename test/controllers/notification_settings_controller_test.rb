require 'test_helper'

class NotificationSettingsControllerTest < ActionDispatch::IntegrationTest
  include PushTestHelper

  test 'only root can open the devices pages' do
    %i[manager member guest].each do |role|
      sign_in_as users(role)
      get notification_settings_path
      assert_redirected_to root_path
      delete session_path
    end
  end

  test 'root sees every member with their devices' do
    add_device(users(:member))
    sign_in_as users(:root)
    get notification_settings_path
    assert_response :success
    assert_select 'td a', text: users(:member).name
    assert_select 'td a', text: users(:other_member).name, count: 0
    get notification_setting_path(users(:member))
    assert_response :success
  end

  test 'root sees the full device details on the member page' do
    device = add_device(users(:member))
    device.update!(user_agent: 'Mozilla/5.0 (Linux; Android 14) Chrome/120')
    sign_in_as users(:root)
    get user_path(users(:member))
    assert_select 'dd', text: %r{Mozilla/5\.0 \(Linux; Android 14\)}
    delete session_path
    sign_in_as users(:manager)
    get user_path(users(:member))
    assert_select 'dd', text: /Mozilla/, count: 0
  end

  test 'root updates a members switches, removes a device and sends a test' do
    sign_in_as users(:root)
    member = users(:member)
    device = add_device(member)
    patch notification_setting_path(member), params: { kinds: %w[event_published] }
    assert NotificationPreference.enabled?(member, 'event_published')
    assert_not NotificationPreference.enabled?(member, 'dues_reminder')
    with_fake_push do |sent|
      post send_test_notification_setting_path(member), params: { device_ids: [ device.id ] }
      assert_equal 1, sent.size
      post send_test_notification_setting_path(member), params: { device_ids: [ device.id ], title: 'Hello', body: 'Bus leaves at 8' }
      assert_equal({ 'title' => 'Hello', 'body' => 'Bus leaves at 8' }, sent.last[:message].slice('title', 'body'))
    end
    delete device_notification_setting_path(member, device_id: device.id)
    assert_not PushSubscription.exists?(device.id)
  end

  test 'root sends only to the ticked devices' do
    sign_in_as users(:root)
    member = users(:member)
    first = add_device(member, 'phone')
    second = add_device(member, 'tablet')
    with_fake_push do |sent|
      post send_test_notification_setting_path(member), params: { device_ids: [ second.id ], title: 'Hi' }
      assert_equal([ second.endpoint ], sent.map { |s| s[:endpoint] })
      post send_test_notification_setting_path(member), params: { device_ids: [ first.id, second.id ] }
      assert_equal 3, sent.size
      post send_test_notification_setting_path(member)
      assert_equal 3, sent.size
      assert_equal I18n.t('notification_settings.pick_device'), flash[:alert]
      other = add_device(users(:other_member))
      post send_test_notification_setting_path(member), params: { device_ids: [ other.id ] }
      assert_equal 3, sent.size
    end
  end

  test 'a device of another member cannot be removed through the wrong member' do
    sign_in_as users(:root)
    other = add_device(users(:other_member))
    delete device_notification_setting_path(users(:member), device_id: other.id)
    assert_response :not_found
    assert PushSubscription.exists?(other.id)
  end
end
