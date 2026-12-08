class Stop < ApplicationRecord
  has_many :event_stops, dependent: :restrict_with_error
  has_many :events, through: :event_stops

  normalizes :name, with: ->(v) { v.strip }
  validates :name, presence: true, uniqueness: { case_sensitive: false }
end
