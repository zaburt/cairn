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
    assert_select 'a', text: users(:member).name
    get notification_setting_path(users(:member))
    assert_response :success
  end

  test 'root updates a members switches, removes a device and sends a test' do
    sign_in_as users(:root)
    member = users(:member)
    device = add_device(member)
    patch notification_setting_path(member), params: { kinds: %w[event_published] }
    assert NotificationPreference.enabled?(member, 'event_published')
    assert_not NotificationPreference.enabled?(member, 'dues_reminder')
    with_fake_push do |sent|
      post send_test_notification_setting_path(member)
      assert_equal 1, sent.size
    end
    delete device_notification_setting_path(member, device_id: device.id)
    assert_not PushSubscription.exists?(device.id)
  end

  test 'a device of another member cannot be removed through the wrong member' do
    sign_in_as users(:root)
    other = add_device(users(:other_member))
    delete device_notification_setting_path(users(:member), device_id: other.id)
    assert_response :not_found
    assert PushSubscription.exists?(other.id)
  end
end
