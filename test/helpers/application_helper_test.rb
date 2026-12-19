require 'test_helper'

class ApplicationHelperTest < ActionView::TestCase
  setup { @time = Time.zone.local(2026, 12, 31, 14, 30) }

  test 'app_version shows the revision only when it is known' do
    version = Rails.application.config.x.version
    Rails.application.config.x.version = { number: '1.2.3', revision: 'abcd1234', date: '2026-12-19' }
    assert_equal '1.2.3 (abcd1234, 2026-12-19)', app_version
    Rails.application.config.x.version = { number: '1.2.3', revision: 'abcd1234', date: nil }
    assert_equal '1.2.3 (abcd1234)', app_version
    Rails.application.config.x.version = { number: '1.2.3', revision: nil }
    assert_equal '1.2.3', app_version
  ensure
    Rails.application.config.x.version = version
  end

  test 'fmt_time defaults to day/month/year and 24 hours' do
    Current.session = nil
    assert_equal '31/12/2026 14:30', fmt_time(@time)
  end

  test "fmt_time follows the user's preferences" do
    Current.session = Session.new(user: users(:member).tap { |u| u.assign_attributes(date_format: 'mdy', time_format: '12h') })
    assert_equal '12/31/2026 02:30 PM', fmt_time(@time)
  end
end
