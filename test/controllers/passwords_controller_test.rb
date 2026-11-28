require 'test_helper'

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  test 'change clears the must_change_password flag' do
    user = users(:must_change)
    sign_in_as user
    patch password_path, params: { current_password: 'password', password: 'newpassword1', password_confirmation: 'newpassword1' }
    assert_redirected_to root_url
    assert_not user.reload.must_change_password?
    assert User.authenticate_login('newbie', 'newpassword1')
  end

  test 'wrong current password is rejected' do
    sign_in_as users(:member)
    patch password_path, params: { current_password: 'bad', password: 'newpassword1', password_confirmation: 'newpassword1' }
    assert_response :unprocessable_content
  end

  test 'too short or unchanged password is rejected' do
    sign_in_as users(:member)
    patch password_path, params: { current_password: 'password', password: 'short', password_confirmation: 'short' }
    assert_response :unprocessable_content
    patch password_path, params: { current_password: 'password', password: 'password', password_confirmation: 'password' }
    assert_response :unprocessable_content
  end
end
