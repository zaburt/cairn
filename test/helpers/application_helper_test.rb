require 'test_helper'

class ApplicationHelperTest < ActionView::TestCase
  setup { @time = Time.zone.local(2026, 12, 31, 14, 30) }

  test 'fmt_time defaults to day/month/year and 24 hours' do
    Current.session = nil
    assert_equal '31/12/2026 14:30', fmt_time(@time)
  end

  test "fmt_time follows the user's preferences" do
    Current.session = Session.new(user: users(:member).tap { |u| u.assign_attributes(date_format: 'mdy', time_format: '12h') })
    assert_equal '12/31/2026 02:30 PM', fmt_time(@time)
  end
end
