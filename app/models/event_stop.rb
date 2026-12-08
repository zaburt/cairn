class EventStop < ApplicationRecord
  belongs_to :event
  belongs_to :stop
  has_many :event_participations, dependent: :nullify

  delegate :name, to: :stop
end
