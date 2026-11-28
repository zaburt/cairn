class EventType < ApplicationRecord
  has_many :events, dependent: :restrict_with_error

  normalizes :name, with: ->(v) { v.strip }
  validates :name, presence: true, uniqueness: { case_sensitive: false }
end
