# A manual dues debt (opening balance, entrance fee, correction) or a payment received by hand.
class DuesEntry < ApplicationRecord
  KINDS = %w[debt payment].freeze

  belongs_to :user
  belongs_to :created_by, class_name: 'User', optional: true

  normalizes :note, with: ->(v) { v.strip.presence }
  validates :kind, inclusion: { in: KINDS }
  validates :amount, numericality: { greater_than: 0 }
  validates :entered_on, presence: true
  validates :note, presence: true, if: -> { kind == 'debt' }

  before_validation { self.entered_on ||= Date.current }

  scope :latest_first, -> { order(entered_on: :desc, id: :desc) }

  KINDS.each do |k|
    define_method(:"#{k}?") { kind == k }
  end
end
