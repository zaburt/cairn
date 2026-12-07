class DuesRate < ApplicationRecord
  validates :year, numericality: { only_integer: true, in: 1900..2200 }, uniqueness: true
  validates :amount, numericality: { greater_than_or_equal_to: 0 }

  scope :latest_first, -> { order(year: :desc) }
end
