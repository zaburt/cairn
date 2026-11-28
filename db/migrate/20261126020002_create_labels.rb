class CreateLabels < ActiveRecord::Migration[8.1]
  def change
    create_table :labels do |t|
      t.string :name, null: false
      t.string :color, null: false, default: '#111111'
      t.string :background_color, null: false, default: '#ffc400'
      t.references :user, foreign_key: true

      t.timestamps
    end
    add_index :labels, 'lower(name)', unique: true, name: 'index_labels_on_lower_name'
  end
end
