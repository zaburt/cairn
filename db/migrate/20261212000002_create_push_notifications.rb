class CreatePushNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :push_subscriptions do |t|
      t.references :user, null: false, foreign_key: true
      t.string :endpoint, null: false
      t.string :p256dh, null: false
      t.string :auth, null: false
      t.string :user_agent
      t.datetime :last_used_at
      t.timestamps
    end
    add_index :push_subscriptions, :endpoint, unique: true

    # A missing row means the kind is enabled (everything is on by default).
    create_table :notification_preferences do |t|
      t.references :user, null: false, foreign_key: true
      t.string :kind, null: false
      t.boolean :enabled, null: false, default: true
      t.timestamps
    end
    add_index :notification_preferences, %i[user_id kind], unique: true

    # Remembers which reminders were already sent so a job re-run never duplicates them.
    create_table :sent_notifications do |t|
      t.references :user, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :subject, null: false
      t.timestamps
    end
    add_index :sent_notifications, %i[user_id kind subject], unique: true
  end
end
