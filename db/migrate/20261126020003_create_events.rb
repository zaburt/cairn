class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :events do |t|
      t.string :name, null: false
      t.datetime :starts_at, null: false
      t.datetime :ends_at
      t.references :event_type, null: false, foreign_key: true
      t.string :status, null: false, default: 'draft'
      t.datetime :registration_deadline
      t.boolean :self_registration, null: false, default: false
      t.decimal :distance, precision: 7, scale: 1
      t.references :created_by, foreign_key: { to_table: :users }

      t.timestamps
    end
    add_index :events, :starts_at

    create_join_table :events, :labels do |t|
      t.index %i[event_id label_id], unique: true
      t.index :label_id
    end
  end
end
