require 'test_helper'

class DuesTest < ActiveSupport::TestCase
  setup do
    this_year = Date.current.year
    DuesRate.create!(year: this_year - 2, amount: 300)
    DuesRate.create!(year: this_year - 1, amount: 400)
    DuesRate.create!(year: this_year, amount: 500)
    DuesRate.create!(year: this_year + 1, amount: 900)
    @member = users(:member)
  end

  test 'balance counts full yearly rates from the start year until now, plus debts, minus payments' do
    @member.update!(membership_started_on: Date.new(Date.current.year - 1, 11, 20))
    assert_equal 900, @member.dues_summary.balance

    @member.dues_entries.create!(kind: 'debt', amount: 250, note: 'Opening balance')
    @member.dues_entries.create!(kind: 'payment', amount: 1000)
    summary = @member.dues_summary
    assert_equal [ 900, 250, 1000, 150 ], [ summary.yearly, summary.debts, summary.payments, summary.balance ]
  end

  test 'without a start date only manual entries count' do
    @member.update!(membership_started_on: nil)
    @member.dues_entries.create!(kind: 'debt', amount: 80, note: 'Entrance fee')
    assert_equal 80, @member.dues_summary.balance
  end

  test 'one rate per year and debts need a note' do
    assert_not DuesRate.new(year: Date.current.year, amount: 1).valid?
    assert_not @member.dues_entries.new(kind: 'debt', amount: 10).valid?
    assert @member.dues_entries.new(kind: 'payment', amount: 10).valid?
    assert_not @member.dues_entries.new(kind: 'payment', amount: 0).valid?
  end
end
