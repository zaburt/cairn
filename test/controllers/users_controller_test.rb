require 'test_helper'

class UsersControllerTest < ActionDispatch::IntegrationTest
  test 'requires sign in' do
    get users_path
    assert_redirected_to new_session_url
  end

  test 'root lists users with search and paging' do
    sign_in_as users(:root)
    get users_path, params: { q: 'mel' }
    assert_response :success
    assert_select 'li a', 'Mel Member'
    assert_select 'li a', text: 'Gus Guest', count: 0
  end

  test 'sorting is done in the database and limited to known columns' do
    sign_in_as users(:root)
    get users_path, params: { sort: 'name', dir: 'desc' }
    names = css_select('.card li > a:not(.avatar)').map(&:text)
    assert_equal names.sort.reverse, names
    get users_path, params: { sort: 'password_digest; drop table users' }
    assert_response :success
    assert_select 'a.sort-link[aria-sort=ascending]', 1
  end

  test 'page size is limited to the offered choices' do
    55.times { |i| User.create!(login: "bulk#{i}", name: "Bulk #{i}", password: 'password1') }
    sign_in_as users(:root)
    get users_path, params: { limit: 100_000 }
    assert_select '.card li', 50
    get users_path, params: { limit: 25 }
    assert_select '.card li', 25
  end

  test 'chosen page size is remembered for later visits' do
    55.times { |i| User.create!(login: "keep#{i}", name: "Keep #{i}", password: 'password1') }
    sign_in_as users(:root)
    get users_path, params: { limit: 25 }
    get users_path
    assert_select '.card li', 25
    assert_equal 25, users(:root).reload.page_size
  end

  test 'row links leave the results frame so detail pages load' do
    sign_in_as users(:root)
    get users_path
    assert_select '.card li a[data-turbo-frame=_top]', minimum: 1
  end

  test 'several roles can be selected at once' do
    sign_in_as users(:root)
    get users_path, params: { role: %w[manager guest] }
    roles = css_select('.card li .chip-type').map(&:text).uniq.sort
    assert_equal [ I18n.t('roles.guest'), I18n.t('roles.manager') ].sort, roles
  end

  test 'filtered results render inside a turbo frame with chips' do
    sign_in_as users(:root)
    get users_path, params: { role: 'member' }
    assert_select 'turbo-frame#results .chip-filter', text: /Member/
    assert_select 'form[data-controller=autosubmit]'
  end

  test 'list is paged at 50' do
    55.times { |i| User.create!(login: "bulk#{i}", name: "Bulk #{i}", password: 'password1') }
    sign_in_as users(:root)
    get users_path
    assert_select '.card li', 50
    assert_select 'nav.pagy'
    get users_path, params: { page: 2 }
    assert_response :success
  end

  test 'member cannot list or open other users but sees own profile' do
    sign_in_as users(:member)
    get users_path
    assert_redirected_to root_url
    get user_path(users(:other_member))
    assert_redirected_to root_url
    get user_path(users(:member))
    assert_select 'dd', '5551112233'
  end

  test 'summit celebration is wired up only on your own profile' do
    sign_in_as users(:member)
    get user_path(users(:member))
    assert_select '[data-controller=summit][data-summit-message-value]'
    sign_in_as users(:manager)
    get user_path(users(:member))
    assert_select '[data-controller=summit]', 0
  end

  test 'manager sees a user events with participation status' do
    sign_in_as users(:manager)
    get user_path(users(:member))
    assert_select 'a.event-row .chip-no_show, a.event-row .chip-registered, a.event-row .chip-attended, a.event-row .chip-cancelled'
  end

  test 'guest cannot list users' do
    sign_in_as users(:guest)
    get users_path
    assert_redirected_to root_url
    get user_path(users(:guest))
    assert_response :success
  end

  test 'manager invites a member with a temporary password' do
    sign_in_as users(:manager)
    assert_difference 'User.count', 1 do
      post users_path, params: { user: { login: 'fresh', name: 'Fresh One', role: 'member', locale: 'tr' } }
    end
    user = User.find_by!(login: 'fresh')
    assert user.must_change_password?
    assert_redirected_to user_path(user)
    assert_match(/\A.*: \w{10}\z/, flash[:notice])
  end

  test 'manager cannot invite a root user' do
    sign_in_as users(:manager)
    assert_no_difference 'User.count' do
      post users_path, params: { user: { login: 'boss', name: 'Boss', role: 'root' } }
    end
    assert_redirected_to root_url
  end

  test 'manager invites another manager' do
    sign_in_as users(:manager)
    assert_difference 'User.count', 1 do
      post users_path, params: { user: { login: 'mgr2', name: 'Second Manager', role: 'manager' } }
    end
    assert_equal 'manager', User.find_by!(login: 'mgr2').role
  end

  test "manager changes a member's role but cannot make root" do
    sign_in_as users(:manager)
    patch user_path(users(:member)), params: { user: { name: 'Changed', role: 'guest' } }
    assert_equal 'guest', users(:member).reload.role
    assert_equal 'Changed', users(:member).name
    patch user_path(users(:member)), params: { user: { role: 'root' } }
    assert_equal 'guest', users(:member).reload.role
  end

  test 'manager cannot edit a root user' do
    sign_in_as users(:manager)
    patch user_path(users(:root)), params: { user: { name: 'Hacked' } }
    assert_not_equal 'Hacked', users(:root).reload.name
  end

  test 'member updates own profile but not role or login' do
    sign_in_as users(:member)
    patch user_path(users(:member)), params: { user: { phone: '5559998877', role: 'root', login: 'hacker' } }
    user = users(:member).reload
    assert_equal '5559998877', user.phone
    assert_equal 'member', user.role
    assert_equal 'member', user.login
  end

  test 'nobody changes their own TCKN' do
    sign_in_as users(:manager)
    patch user_path(users(:manager)), params: { user: { id_number: '10000000146', name: 'Mia' } }
    assert_nil users(:manager).reload.id_number
    assert_equal 'Mia', users(:manager).name
  end

  test "manager sets a member's TCKN" do
    sign_in_as users(:manager)
    patch user_path(users(:member)), params: { user: { id_number: '10000000146' } }
    assert_equal '10000000146', users(:member).reload.id_number
  end

  test 'member cannot edit others' do
    sign_in_as users(:member)
    patch user_path(users(:other_member)), params: { user: { name: 'X' } }
    assert_redirected_to root_url
    assert_not_equal 'X', users(:other_member).reload.name
  end

  test 'manager deactivates and reactivates a member' do
    sign_in_as users(:manager)
    post deactivate_user_path(users(:member))
    assert_not users(:member).reload.active?
    post activate_user_path(users(:member))
    assert users(:member).reload.active?
  end

  test 'manager cannot deactivate a root user and root cannot deactivate self' do
    sign_in_as users(:manager)
    post deactivate_user_path(users(:root))
    assert users(:root).reload.active?
    sign_out
    sign_in_as users(:root)
    post deactivate_user_path(users(:root))
    assert users(:root).reload.active?
  end

  test 'reset password forces a change at next login' do
    sign_in_as users(:manager)
    post reset_password_user_path(users(:member))
    assert users(:member).reload.must_change_password?
    assert_not User.authenticate_login('member', 'password')
  end

  test 'staff can require a password change and members cannot' do
    member = users(:member)
    sign_in_as users(:manager)
    patch user_path(member), params: { user: { must_change_password: '1' } }
    assert member.reload.must_change_password?

    sign_in_as member
    patch user_path(member), params: { user: { must_change_password: '0' } }
    assert member.reload.must_change_password?
  end
end
