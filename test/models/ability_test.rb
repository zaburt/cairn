require 'test_helper'

class AbilityTest < ActiveSupport::TestCase
  def ability(key) = Ability.new(users(key))

  test 'anonymous and inactive users can do nothing' do
    assert Ability.new(nil).cannot?(:read, User)
    assert ability(:inactive).cannot?(:read, User)
  end

  test 'root can do everything' do
    a = ability(:root)
    assert a.can?(:manage, :all)
    assert a.can?(:create, User.new(role: 'root'))
    assert a.can?(:deactivate, users(:manager))
  end

  test 'manager manages non-root users only' do
    a = ability(:manager)
    assert a.can?(:create, User.new(role: 'member'))
    assert a.can?(:create, User.new(role: 'guest'))
    assert a.can?(:create, User.new(role: 'manager'))
    assert a.cannot?(:create, User.new(role: 'root'))
    assert a.can?(:update, users(:member))
    assert a.can?(:deactivate, users(:member))
    assert a.can?(:reset_password, users(:member))
    assert a.can?(:view_private, users(:member))
    assert a.cannot?(:update, users(:root))
    assert a.cannot?(:deactivate, users(:root))
    assert a.cannot?(:reset_password, users(:root))
  end

  test 'member sees only own user record' do
    a = ability(:member)
    assert a.cannot?(:read, users(:other_member))
    assert a.cannot?(:list, User)
    assert a.cannot?(:view_private, users(:other_member))
    assert a.can?(:view_private, users(:member))
    assert a.can?(:update, users(:member))
    assert a.cannot?(:update, users(:other_member))
    assert a.cannot?(:create, User.new(role: 'member'))
    assert a.cannot?(:deactivate, users(:other_member))
  end

  test 'guest only has own profile' do
    a = ability(:guest)
    assert a.can?(:read, users(:guest))
    assert a.can?(:update, users(:guest))
    assert a.cannot?(:read, users(:member))
    assert a.cannot?(:list, User)
  end
end
