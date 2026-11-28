class Label < ApplicationRecord
  HEX = /\A#\h{6}\z/

  belongs_to :user, optional: true
  has_and_belongs_to_many :events

  normalizes :name, with: ->(v) { v.strip }
  validates :name, presence: true, uniqueness: { case_sensitive: false }
  validates :color, :background_color, format: { with: HEX }

  def style
    "color: #{color}; background-color: #{background_color};"
  end
end
