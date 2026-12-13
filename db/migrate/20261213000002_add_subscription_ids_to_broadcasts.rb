class AddSubscriptionIdsToBroadcasts < ActiveRecord::Migration[8.1]
  def change
    add_column :broadcasts, :subscription_ids, :integer, array: true, null: false, default: []
  end
end
