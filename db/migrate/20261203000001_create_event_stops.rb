class CreateEventStops < ActiveRecord::Migration[8.1]
  def change
    create_table :stops do |t|
      t.string :name, null: false

      t.timestamps
    end
    add_index :stops, 'lower(name)', unique: true, name: 'index_stops_on_lower_name'

    create_table :event_stops do |t|
      t.references :event, null: false, foreign_key: true
      t.references :stop, null: false, foreign_key: true

      t.timestamps
    end
    add_index :event_stops, %i[event_id stop_id], unique: true
    add_reference :event_participations, :event_stop, foreign_key: { on_delete: :nullify }
  end
end
