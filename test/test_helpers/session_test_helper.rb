module SessionTestHelper
  def sign_in_as(user, password: 'password')
    post session_path, params: { login: user.username, password: password }
  end

  def sign_out
    delete session_path
  end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include SessionTestHelper
end
