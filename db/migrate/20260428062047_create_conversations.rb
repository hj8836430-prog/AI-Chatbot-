class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.string :session_id
      t.string :role
      t.text :message

      t.timestamps
    end
  end
end
