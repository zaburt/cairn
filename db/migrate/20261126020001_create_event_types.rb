class CreateEventTypes < ActiveRecord::Migration[8.1]
  def change
    create_table :event_types do |t|
      t.string :name, null: false

      t.timestamps
    end
    add_index :event_types, 'lower(name)', unique: true, name: 'index_event_types_on_lower_name'
  end
end
