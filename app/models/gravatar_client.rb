require 'net/http'
require 'digest'

# Fetches a Gravatar image. Returns { data:, content_type: }, nil when the
# email has no Gravatar (404), and raises GravatarClient::Error on any failure.
class GravatarClient
  class Error < StandardError; end

  TIMEOUT = 2
  SIZE = 256

  def self.fetch(email)
    hash = Digest::SHA256.hexdigest(email.to_s.strip.downcase)
    uri = URI("https://gravatar.com/avatar/#{hash}?s=#{SIZE}&d=404")
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT,
                                                   read_timeout: TIMEOUT) { |http| http.get(uri.request_uri) }
    case response
    when Net::HTTPSuccess then { data: response.body, content_type: response['Content-Type'].to_s.split(';').first }
    when Net::HTTPNotFound then nil
    else raise Error, "Gravatar returned #{response.code}"
    end
  rescue Error
    raise
  rescue StandardError => e
    raise Error, e.message
  end
end
