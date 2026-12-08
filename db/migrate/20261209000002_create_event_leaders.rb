class CreateEventLeaders < ActiveRecord::Migration[8.1]
  def change
    create_table :event_leaders do |t|
      t.references :event, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamps
    end
    add_index :event_leaders, %i[event_id user_id], unique: true
  end
end
