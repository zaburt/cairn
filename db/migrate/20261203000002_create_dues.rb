class CreateDues < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :membership_started_on, :date

    create_table :dues_rates do |t|
      t.integer :year, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false

      t.timestamps
    end
    add_index :dues_rates, :year, unique: true

    create_table :dues_entries do |t|
      t.references :user, null: false, foreign_key: true
      t.references :created_by, foreign_key: { to_table: :users }
      t.string :kind, null: false
      t.decimal :amount, precision: 10, scale: 2, null: false
      t.date :entered_on, null: false
      t.text :note

      t.timestamps
    end
  end
end
