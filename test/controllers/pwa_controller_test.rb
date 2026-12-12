require 'test_helper'

class PwaControllerTest < ActionDispatch::IntegrationTest
  test 'manifest is public and names the app Baba' do
    get pwa_manifest_path
    assert_response :success
    manifest = JSON.parse(response.body)
    assert_equal 'Baba', manifest['name']
    assert_equal 'standalone', manifest['display']
    assert_includes manifest['icons'].pluck('purpose'), 'maskable'
  end

  test 'the test site gets its own name and icons' do
    get pwa_manifest_path, headers: { 'Host' => 'baba-test.example.com' }
    manifest = JSON.parse(response.body)
    assert_equal 'Baba Test', manifest['name']
    assert_equal [ '/icon-test-192.png', '/icon-test-512.png', '/icon-test-maskable-512.png' ], manifest['icons'].pluck('src')
    get new_session_path, headers: { 'Host' => 'baba-test.example.com' }
    assert_select 'link[rel=apple-touch-icon][href=?]', '/apple-touch-icon-test.png'
    get pwa_service_worker_path, headers: { 'Host' => 'baba-test.example.com' }
    assert_includes response.body, "ICON = '/icon-test-192.png'"
  end

  test 'service worker is public javascript' do
    get pwa_service_worker_path
    assert_response :success
    assert_match(/javascript/, response.media_type)
    assert_includes response.body, '/offline.html'
    assert_match(/Assets version: \h{12}/, response.body)
  end

  test 'layout links the manifest when signed in' do
    sign_in_as users(:member)
    get root_path
    assert_select 'link[rel=manifest]'
    assert_select 'meta[name=theme-color]', 2
    assert_select '.pwa-bar[hidden]'
    assert_select '.sidefoot button[hidden][data-pwa-target=menuItem]'
  end
end
