require 'test_helper'

class UserTest < ActiveSupport::TestCase
  def build(attrs = {})
    User.new({ login: 'new.user', name: 'New User', password: 'password1' }.merge(attrs))
  end

  test 'valid with minimal attributes' do
    assert build.valid?
  end

  test 'login cannot contain @ or spaces and is unique ignoring case' do
    assert_not build(login: 'a@b').valid?
    assert_not build(login: 'a b').valid?
    assert_not build(login: 'MEMBER').valid?
  end

  test 'generated logins are first.last in ASCII, trying middle names only on a clash' do
    assert_equal 'ayse.yilmaz', User.unique_login_for('Ayşe Yılmaz')
    assert_equal 'ayse.yilmaz', User.unique_login_for('Ayşe Nur Yılmaz')
    assert_equal 'ayse', User.unique_login_for('Ayşe')
    User.create!(login: 'ayse.yilmaz', name: 'Ayşe Yılmaz', password: 'password1')
    assert_equal 'ayse.nur.yilmaz', User.unique_login_for('Ayşe Nur Yılmaz')
    assert_equal 'ayse.yilmaz2', User.unique_login_for('Ayşe Yılmaz')
  end

  test 'email is optional, normalized and unique' do
    assert build(email: '').valid?
    assert_nil build(email: '').email
    assert_equal 'x@example.com', build(email: ' X@Example.com ').email
    assert_not build(email: 'MEMBER@example.com').valid?
  end

  test 'password minimum length' do
    assert_not build(password: 'short').valid?
  end

  test 'role must be known' do
    assert_not build(role: 'admin').valid?
  end

  test 'TCKN validation' do
    assert User.valid_tckn?('10000000146')
    assert_not User.valid_tckn?('10000000147')
    assert_not User.valid_tckn?('00000000000')
    assert_not User.valid_tckn?('123')
    assert build(id_number: '10000000146').valid?
    assert_not build(id_number: '11111111111').valid?
    assert build(id_number: '').valid?
  end

  test 'id_number is unique' do
    users(:member).update!(id_number: '10000000146')
    assert_not build(id_number: '10000000146').valid?
  end

  test 'authenticate_login by login or email, active only' do
    assert_equal users(:member), User.authenticate_login('member', 'password')
    assert_equal users(:member), User.authenticate_login('member@example.com', 'password')
    assert_nil User.authenticate_login('member', 'wrong')
    assert_nil User.authenticate_login('gone', 'password')
    assert_nil User.authenticate_login('', 'password')
  end

  test 'reset_password! forces a change and drops sessions' do
    user = users(:member)
    user.sessions.create!
    user.reset_password!('temp12345')
    assert user.must_change_password?
    assert_empty user.sessions
  end

  test 'search ignores accents and case' do
    users(:member).update!(name: 'Şule Çelik')
    assert_includes User.search('sule celik'), users(:member)
  end

  test 'date and time formats default and are validated' do
    user = users(:member)
    assert_equal 'dmy', user.date_format
    assert_equal '24h', user.time_format
    user.date_format = 'bogus'
    assert_not user.valid?
  end

  test 'theme defaults to auto and is validated' do
    user = users(:member)
    assert_equal 'auto', user.theme
    user.theme = 'neon'
    assert_not user.valid?
  end

  test 'required_attribute? follows the presence validations' do
    assert User.required_attribute?(:name)
    assert_not User.required_attribute?(:phone)
  end
end
