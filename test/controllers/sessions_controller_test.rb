require 'test_helper'

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test 'new' do
    get new_session_path
    assert_response :success
  end

  test 'login by username' do
    post session_path, params: { login: 'member', password: 'password' }
    assert_redirected_to root_url
    assert cookies[:session_id]
  end

  test 'login by email, case-insensitive' do
    post session_path, params: { login: 'Member@Example.com', password: 'password' }
    assert_redirected_to root_url
  end

  test 'wrong password' do
    post session_path, params: { login: 'member', password: 'nope' }
    assert_redirected_to new_session_path(login: 'member')
    assert_empty cookies[:session_id].to_s
  end

  test 'unknown login' do
    post session_path, params: { login: 'nobody', password: 'password' }
    assert_response :redirect
    assert_empty cookies[:session_id].to_s
  end

  test 'deactivated user cannot log in' do
    post session_path, params: { login: 'gone', password: 'password' }
    assert_empty cookies[:session_id].to_s
  end

  test 'deactivating a user ends their session' do
    sign_in_as users(:member)
    get root_url
    assert_response :success
    users(:member).deactivate!
    get root_url
    assert_redirected_to new_session_url
  end

  test 'remember me sets a persistent cookie, otherwise a session cookie' do
    post session_path, params: { login: 'member', password: 'password', remember_me: '1' }
    assert_match(/expires=/i, Array(response.headers['Set-Cookie']).join("\n"))
    sign_out
    post session_path, params: { login: 'member', password: 'password' }
    assert_no_match(/expires=/i, Array(response.headers['Set-Cookie']).join("\n"))
  end

  test 'forced password change at first login' do
    sign_in_as users(:must_change)
    get users_path
    assert_redirected_to edit_password_url
    get edit_password_path
    assert_response :success
  end

  test 'destroy' do
    sign_in_as users(:member)
    delete session_path
    assert_redirected_to new_session_path
    get root_url
    assert_redirected_to new_session_url
  end
end
