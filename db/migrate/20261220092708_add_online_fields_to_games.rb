class AddOnlineFieldsToGames < ActiveRecord::Migration[7.1]
  def up
    if column_exists?(:games, :mode)
      # すでにある場合：空の行を "cpu" にして、デフォルト値と必須を設定する
      execute "UPDATE games SET mode = 'cpu' WHERE mode IS NULL"
      change_column_default :games, :mode, "cpu"
      change_column_null :games, :mode, false
    else
      add_column :games, :mode, :string, null: false, default: "cpu"
    end

    add_column :games, :room_code, :string unless column_exists?(:games, :room_code)

    unless column_exists?(:games, :guest_id)
      add_reference :games, :guest, foreign_key: { to_table: :users }, null: true
    end

    add_index :games, :room_code unless index_exists?(:games, :room_code)
  end

  def down
    remove_index :games, :room_code if index_exists?(:games, :room_code)
    remove_reference :games, :guest, foreign_key: { to_table: :users } if column_exists?(:games, :guest_id)
    remove_column :games, :room_code if column_exists?(:games, :room_code)
    remove_column :games, :mode if column_exists?(:games, :mode)
  end
end