require 'test_helper'

class AvatarTest < ActiveSupport::TestCase
  class FakeClient
    attr_reader :calls

    def initialize(result)
      (@result = result
       @calls = 0)
    end

    def fetch(_email)
      @calls += 1
      raise GravatarClient::Error, 'down' if @result == :error
      @result
    end
  end

  PNG = File.binread(Rails.root.join('test/fixtures/files/avatar.png'))
  GRAVATAR = { data: PNG, content_type: 'image/png' }.freeze

  setup { @user = users(:member) }

  test 'accepts png and rejects gif' do
    @user.avatar.attach(io: File.open(file_fixture('avatar.png')), filename: 'a.png', content_type: 'image/png')
    assert @user.valid?
    @user.avatar.attach(io: File.open(file_fixture('avatar.gif')), filename: 'a.gif', content_type: 'image/gif')
    assert_not @user.valid?
  end

  test 'initials' do
    assert_equal 'MM', @user.initials
  end

  test 'fetches and stores a gravatar when never fetched' do
    client = FakeClient.new(GRAVATAR)
    @user.refresh_gravatar!(client: client)
    assert @user.gravatar.attached?
    assert_equal @user.gravatar.blob, @user.avatar_image.blob
    assert @user.gravatar_fetched_at > 1.minute.ago
  end

  test 'does not refetch within a day, refetches after' do
    client = FakeClient.new(GRAVATAR)
    @user.refresh_gravatar!(client: client)
    @user.refresh_gravatar!(client: client)
    assert_equal 1, client.calls
    @user.update_columns(gravatar_fetched_at: 2.days.ago)
    @user.refresh_gravatar!(client: client)
    assert_equal 2, client.calls
  end

  test '404 falls back to nothing and is remembered' do
    @user.refresh_gravatar!(client: FakeClient.new(GRAVATAR))
    @user.update_columns(gravatar_fetched_at: 2.days.ago)
    client = FakeClient.new(nil)
    @user.refresh_gravatar!(client: client)
    assert_not @user.reload.gravatar.attached?
    assert_nil @user.avatar_image
    @user.refresh_gravatar!(client: client)
    assert_equal 1, client.calls
  end

  test 'failure keeps the stored copy and retries after a short delay' do
    @user.refresh_gravatar!(client: FakeClient.new(GRAVATAR))
    @user.update_columns(gravatar_fetched_at: 2.days.ago)
    client = FakeClient.new(:error)
    @user.refresh_gravatar!(client: client)
    assert @user.gravatar.attached?
    @user.refresh_gravatar!(client: client)
    assert_equal 1, client.calls
    @user.update_columns(gravatar_fetched_at: 2.days.ago)
    @user.refresh_gravatar!(client: client)
    assert_equal 2, client.calls
  end

  test 'users without an email or with an uploaded avatar skip gravatar' do
    client = FakeClient.new(GRAVATAR)
    users(:other_member).refresh_gravatar!(client: client)
    @user.avatar.attach(io: File.open(file_fixture('avatar.png')), filename: 'a.png', content_type: 'image/png')
    @user.refresh_gravatar!(client: client)
    assert_equal 0, client.calls
    assert_equal @user.avatar.blob, @user.avatar_image.blob
  end
end
