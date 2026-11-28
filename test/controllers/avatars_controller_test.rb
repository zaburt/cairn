require 'test_helper'

class AvatarsControllerTest < ActionDispatch::IntegrationTest
  setup do
    # Never hit the network from tests.
    GravatarClient.singleton_class.alias_method :__orig_fetch, :fetch
    GravatarClient.define_singleton_method(:fetch) { |_email| nil }
  end

  teardown do
    GravatarClient.singleton_class.alias_method :fetch, :__orig_fetch
  end

  test 'requires sign in' do
    get avatar_user_path(users(:member))
    assert_redirected_to new_session_url
  end

  test 'initials svg fallback with cache headers' do
    sign_in_as users(:other_member)
    get avatar_user_path(users(:member))
    assert_response :success
    assert_equal 'image/svg+xml', response.media_type
    assert_includes response.body, '>MM<'
    assert_match(/max-age=86400/, response.headers['Cache-Control'])
  end

  test 'serves an uploaded image resized' do
    users(:member).avatar.attach(io: File.open(file_fixture('avatar.png')), filename: 'a.png', content_type: 'image/png')
    sign_in_as users(:other_member)
    get avatar_user_path(users(:member))
    assert_response :success
    assert_equal 'image/png', response.media_type
    assert_operator response.body.bytesize, :>, 0
  end

  test 'member uploads and removes own avatar' do
    sign_in_as users(:member)
    patch user_path(users(:member)), params: { user: { avatar: fixture_file_upload('avatar.png', 'image/png') } }
    assert users(:member).reload.avatar.attached?
    patch user_path(users(:member)), params: { user: { name: 'Mel Member' }, remove_avatar: '1' }
    assert_not users(:member).reload.avatar.attached?
  end

  test 'gif upload is rejected' do
    sign_in_as users(:member)
    patch user_path(users(:member)), params: { user: { avatar: fixture_file_upload('avatar.gif', 'image/gif') } }
    assert_response :unprocessable_content
    assert_not users(:member).reload.avatar.attached?
  end

  test "manager replaces a member's avatar, member cannot replace another's" do
    sign_in_as users(:other_member)
    patch user_path(users(:member)), params: { user: { avatar: fixture_file_upload('avatar.png', 'image/png') } }
    assert_not users(:member).reload.avatar.attached?
    sign_out
    sign_in_as users(:manager)
    patch user_path(users(:member)), params: { user: { avatar: fixture_file_upload('avatar.png', 'image/png') } }
    assert users(:member).reload.avatar.attached?
  end

  test 'lists render avatar images' do
    sign_in_as users(:member)
    get event_path(events(:upcoming))
    assert_select "img.avatar[src^='/users/']"
  end
end
