class CreateSharedStops < ActiveRecord::Migration[8.1]
  def up
    create_table :stops do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :stops, 'lower(name)', unique: true, name: 'index_stops_on_lower_name'

    add_reference :event_stops, :stop, foreign_key: true

    execute <<~SQL
      INSERT INTO stops (name, created_at, updated_at)
      SELECT MIN(name), NOW(), NOW() FROM event_stops GROUP BY lower(name)
    SQL
    execute <<~SQL
      UPDATE event_stops SET stop_id = stops.id FROM stops WHERE lower(stops.name) = lower(event_stops.name)
    SQL
    # An event that listed the same place twice with different casing keeps one row.
    execute <<~SQL
      UPDATE event_participations SET event_stop_id = keep.id
      FROM event_stops dup JOIN (SELECT event_id, stop_id, MIN(id) AS id FROM event_stops GROUP BY event_id, stop_id) keep
        ON keep.event_id = dup.event_id AND keep.stop_id = dup.stop_id
      WHERE event_participations.event_stop_id = dup.id AND dup.id <> keep.id
    SQL
    execute <<~SQL
      DELETE FROM event_stops WHERE id NOT IN (SELECT MIN(id) FROM event_stops GROUP BY event_id, stop_id)
    SQL

    change_column_null :event_stops, :stop_id, false
    remove_column :event_stops, :name
    remove_column :event_stops, :position
    add_index :event_stops, %i[event_id stop_id], unique: true
  end

  def down
    add_column :event_stops, :name, :string
    add_column :event_stops, :position, :integer, default: 0, null: false
    execute 'UPDATE event_stops SET name = stops.name FROM stops WHERE stops.id = event_stops.stop_id'
    change_column_null :event_stops, :name, false
    remove_index :event_stops, %i[event_id stop_id]
    remove_reference :event_stops, :stop, foreign_key: true
    drop_table :stops
  end
end
