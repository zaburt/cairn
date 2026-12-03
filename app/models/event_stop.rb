class EventStop < ApplicationRecord
  belongs_to :event
  has_many :event_participations, dependent: :nullify

  normalizes :name, with: ->(v) { v.strip }
  validates :name, presence: true
end
