# A message of the game master shows « MJ » (« GM ») as its author, in the language of each reader (decision of
# 1 December): the role is kept on the line, its name is never written in it
class AddAuthorGameMasterToChatMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :chat_messages, :author_game_master, :boolean, default: false, null: false
  end
end
