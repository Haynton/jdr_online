# The journal of the live streams of a game table: each message numbered within its stream, so that a page that missed
# some asks for them again (LiveStreamJournal)
class CreateLiveStreamMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :live_stream_messages do |table|
      table.references :game_table, null: false, foreign_key: { on_delete: :cascade }, index: false
      table.string :stream_name, null: false
      table.bigint :position, null: false
      table.text :content, null: false
      table.datetime :created_at, null: false
    end
    add_index :live_stream_messages, %i[stream_name position], unique: true
    add_index :live_stream_messages, %i[game_table_id created_at]
  end
end
