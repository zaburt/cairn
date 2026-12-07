require 'test_helper'

class DuesControllerTest < ActionDispatch::IntegrationTest
  test 'only root manages yearly rates' do
    sign_in_as users(:manager)
    get dues_rates_path
    assert_redirected_to root_path
    assert_no_difference 'DuesRate.count' do
      post dues_rates_path, params: { dues_rate: { year: 2030, amount: 100 } }
    end

    sign_in_as users(:root)
    assert_difference 'DuesRate.count', 1 do
      post dues_rates_path, params: { dues_rate: { year: 2030, amount: 100 } }
    end
    assert_redirected_to dues_rates_path
  end

  test 'managers record payments and debts, members cannot' do
    sign_in_as users(:manager)
    assert_difference 'DuesEntry.count', 2 do
      post user_dues_entries_path(users(:member)), params: { dues_entry: { kind: 'payment', amount: '50.5' } }
      post user_dues_entries_path(users(:member)), params: { dues_entry: { kind: 'debt', amount: '20', note: 'Old debt' } }
    end
    assert_equal users(:manager), users(:member).dues_entries.last.created_by

    sign_in_as users(:member)
    assert_no_difference 'DuesEntry.count' do
      post user_dues_entries_path(users(:member)), params: { dues_entry: { kind: 'payment', amount: '1' } }
    end
    assert_redirected_to root_path
  end

  test 'member sees own dues but not someone else, and cannot set the start date' do
    users(:member).dues_entries.create!(kind: 'debt', amount: 75, note: 'Carried over')
    sign_in_as users(:member)
    get user_path(users(:member))
    assert_select 'h2', text: I18n.t('dues.title')
    assert_includes response.body, '75.00 TL'

    patch user_path(users(:member)), params: { user: { name: 'Member', membership_started_on: '2020-01-01' } }
    assert_nil users(:member).reload.membership_started_on

    sign_in_as users(:root)
    patch user_path(users(:member)), params: { user: { membership_started_on: '2020-01-01' } }
    assert_equal Date.new(2020, 1, 1), users(:member).reload.membership_started_on
  end

  test 'dues report lists owing members and exports CSV' do
    DuesRate.create!(year: Date.current.year, amount: 500)
    users(:member).update!(membership_started_on: Date.current.beginning_of_year)
    users(:other_member).update!(membership_started_on: Date.current.beginning_of_year)
    users(:other_member).dues_entries.create!(kind: 'payment', amount: 500)
    sign_in_as users(:manager)
    get dues_reports_path(owing: 1)
    assert_response :success
    assert_includes response.body, users(:member).name
    assert_not_includes response.body, users(:other_member).name
    get dues_reports_path(format: :csv)
    assert_response :success
    assert_includes response.body, users(:other_member).name
  end
end
