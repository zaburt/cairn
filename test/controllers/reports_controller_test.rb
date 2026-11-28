require 'test_helper'

class ReportsControllerTest < ActionDispatch::IntegrationTest
  test 'members and guests cannot open reports' do
    [ :member, :guest ].each do |u|
      sign_in_as users(u)
      get reports_path
      assert_redirected_to root_url
      sign_out
    end
  end

  test 'manager sees the member summary and the per-event view' do
    sign_in_as users(:manager)
    get reports_path
    assert_select 'a.card', 2
    get members_reports_path
    assert_response :success
    assert_select 'th a.sort-link', minimum: 6
    assert_select 'tbody tr td a', text: 'Otto Member'
    assert_select 'tbody tr td a', text: 'Old Hike'
    get events_reports_path
    assert_select 'tbody tr td a', text: 'Old Hike'
    assert_select '.stat-tile', minimum: 2
    assert_select 'th a.sort-link', minimum: 8
    get members_reports_path, params: { from: 60.days.ago.to_date.iso8601 }
    assert_response :success
  end

  test 'member rows show counts of attended, no-shows and the rest' do
    sign_in_as users(:manager)
    get members_reports_path
    row = css_select('tbody tr').find { |tr| tr.text.include?('Mel Member') }
    cells = row.css('td').map { |td| td.text.strip }
    assert_equal '0', cells[1] # attended
    assert_equal '1', cells[2] # no-shows
  end

  test 'sorting runs in the database and ignores unknown columns' do
    sign_in_as users(:manager)
    get members_reports_path, params: { sort: 'name', dir: 'desc' }
    names = css_select('tbody tr td:first-child').map(&:text)
    assert_equal names.sort.reverse, names
    get members_reports_path
    attended = css_select('tbody tr td:nth-child(2)').map { |c| c.text.to_i }
    assert_equal attended.sort.reverse, attended
    %w[no_show cancelled registered rate last].each do |column|
      get members_reports_path, params: { sort: column, dir: 'asc' }
      assert_response :success
    end
    get members_reports_path, params: { sort: 'x; drop table users' }
    assert_response :success
  end

  test 'csv exports' do
    sign_in_as users(:manager)
    get events_reports_path(format: :csv)
    assert_response :success
    assert_match(%r{text/csv}, response.content_type)
    assert response.body.start_with?("\uFEFF")
    assert_includes response.body, 'Old Hike'
    get members_reports_path(format: :csv)
    assert_includes response.body, 'Otto Member;other;1;0;0;0;100;Old Hike'
  end

  test 'event summary counts participations per event and sorts in the database' do
    sign_in_as users(:manager)
    get events_reports_path, params: { sort: 'attended', dir: 'desc' }
    assert_response :success
    assert_select 'tbody tr', minimum: 1
    row = css_select('tbody tr').find { |tr| tr.text.include?('Old Hike') }
    assert_equal '1', row.css('td')[5].text.strip # attended
    get events_reports_path, params: { sort: 'x; drop table events' }
    assert_response :success
  end

  test 'quick search narrows both reports' do
    sign_in_as users(:manager)
    get members_reports_path, params: { q: 'Otto' }
    assert_select 'tbody tr td a', text: 'Otto Member'
    assert_select 'tbody tr', count: 1
    get events_reports_path, params: { q: 'Old Hike' }
    assert_select 'tbody tr', count: 1
    get events_reports_path, params: { q: 'zzzz' }
    assert_select 'tbody tr', count: 0
  end

  test 'reports link only visible to staff' do
    sign_in_as users(:member)
    get events_path
    assert_select "nav.sidenav a[href='/reports']", count: 0
    sign_out
    sign_in_as users(:manager)
    get events_path
    assert_select "nav.sidenav a[href='/reports']"
  end
end
