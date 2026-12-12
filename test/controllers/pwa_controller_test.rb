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
    assert_select '.pwa-bar[hidden]'
    assert_select '.sidefoot button[hidden][data-pwa-target=menuItem]'
  end
end
