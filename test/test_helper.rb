ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
require 'rails/test_help'
require_relative 'test_helpers/session_test_helper'
require_relative 'test_helpers/push_test_helper'

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Adds a (shared) boarding stop to an event and returns the EventStop row.
    def add_stop(event, name)
      event.event_stops.create!(stop: Stop.find_or_create_by!(name: name))
    end
  end
end
