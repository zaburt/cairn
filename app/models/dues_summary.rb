# What a member owes: every yearly rate from the membership start year up to the current year,
# plus manual debts, minus payments. A positive balance is money owed.
DuesSummary = Struct.new(:yearly, :debts, :payments, keyword_init: true) do
  def balance = yearly + debts - payments

  # Summaries for many users with two queries; returns { user_id => DuesSummary }.
  def self.for(users)
    users = users.to_a
    rates = DuesRate.pluck(:year, :amount)
    sums = DuesEntry.where(user_id: users.map(&:id)).group(:user_id, :kind).sum(:amount)
    this_year = Date.current.year
    users.to_h do |user|
      from = user.membership_started_on&.year
      yearly = from ? rates.select { |year, _| year.between?(from, this_year) }.sum(&:last) : 0
      [ user.id, new(yearly: yearly, debts: sums.fetch([ user.id, 'debt' ], 0), payments: sums.fetch([ user.id, 'payment' ], 0)) ]
    end
  end
end
