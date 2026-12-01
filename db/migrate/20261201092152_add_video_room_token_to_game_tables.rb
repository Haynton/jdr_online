# Every table gets the name of its room in the video call (LiveKit): a secret token, impossible to guess, so that the
# name of a room says nothing of its table. The tables made before get one here, in SQL, as for the invitation token
# (a migration does not rely on the models). From now on, has_secure_token gives one to each new table (GameTable)
class AddVideoRoomTokenToGameTables < ActiveRecord::Migration[8.1]
  def up
    add_column :game_tables, :video_room_token, :string
    execute <<~SQL.squish
      UPDATE game_tables SET video_room_token = replace(gen_random_uuid()::text, '-', '')
    SQL
    add_index :game_tables, :video_room_token, unique: true
  end

  def down
    remove_index :game_tables, :video_room_token
    remove_column :game_tables, :video_room_token
  end
end
