require 'test_helper'

class ImportsControllerTest < ActionDispatch::IntegrationTest
  def upload(csv, **params)
    file = Rack::Test::UploadedFile.new(StringIO.new(csv), 'text/csv', original_filename: 'in.csv')
    post imports_path, params: { kind: 'users', file: file }.merge(params)
  end

  test 'only root can import' do
    sign_in_as users(:manager)
    get new_import_path
    assert_redirected_to root_path
    assert_no_difference 'User.count' do
      upload("name,login\nA,aaa\n")
    end
  end

  test 'root previews and then imports, passwords are shown once' do
    sign_in_as users(:root)
    get new_import_path
    assert_response :success
    assert_no_difference 'User.count' do
      upload("name,login\nA,aaa\n", dry_run: '1')
    end
    assert_response :success
    assert_difference 'User.count', 1 do
      upload("name,login\nA,aaa\n")
    end
    assert_select 'code'
  end

  test 'errors are listed and nothing is saved' do
    sign_in_as users(:root)
    assert_no_difference 'User.count' do
      upload("name,login\nA,aaa\nB,#{users(:member).login}\n")
    end
    assert_response :unprocessable_content
    assert_select 'td', text: /Line 3|Satır 3/
  end

  test 'template downloads as csv' do
    sign_in_as users(:root)
    get template_imports_path(kind: 'events')
    assert_response :success
    assert_match 'text/csv', response.media_type
    assert_includes response.body, 'starts_at'
  end
end
