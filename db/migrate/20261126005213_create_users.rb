class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :username, null: false
      t.string :email
      t.string :password_digest, null: false
      t.string :name, null: false
      t.string :phone
      t.string :id_number
      t.string :license_number
      t.string :membership_number
      t.string :role, null: false, default: 'member'
      t.boolean :active, null: false, default: true
      t.string :locale, null: false, default: 'en'
      t.string :date_format, null: false, default: 'dmy'
      t.string :time_format, null: false, default: '24h'
      t.string :theme, null: false, default: 'auto'
      t.integer :page_size, null: false, default: 50
      t.boolean :must_change_password, null: false, default: false
      t.datetime :gravatar_fetched_at

      t.timestamps
    end
    add_index :users, 'lower(username)', unique: true, name: 'index_users_on_lower_username'
    add_index :users, 'lower(email)', unique: true, where: 'email IS NOT NULL', name: 'index_users_on_lower_email'
    add_index :users, :id_number, unique: true, where: 'id_number IS NOT NULL'
  end
end
