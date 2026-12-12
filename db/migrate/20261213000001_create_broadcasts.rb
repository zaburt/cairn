class CreateBroadcasts < ActiveRecord::Migration[8.1]
  def change
    create_table :broadcasts do |t|
      t.references :sender, null: false, foreign_key: { to_table: :users }
      t.string :title, null: false
      t.text :body, null: false
      t.string :url, null: false, default: '/'
      t.boolean :everyone, null: false, default: false
      t.integer :user_ids, array: true, null: false, default: []
      t.datetime :scheduled_for
      t.string :status, null: false, default: 'scheduled'
      t.datetime :sent_at
      t.integer :recipient_count
      t.integer :device_count
      t.timestamps
    end
    add_index :broadcasts, :status
  end
end
