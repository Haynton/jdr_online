# A private message (decision of 1 December: « /mp Aria … », or « Message privé » from the sheet or the token of a
# player): read by its author and the one it is for only. The name of who receives it is kept on the line, like the one
# of its author: the line stays when their account is deleted; the game master shows as « MJ » in each language
class AddRecipientToChatMessages < ActiveRecord::Migration[8.1]
  def change
    add_reference :chat_messages, :recipient, foreign_key: { to_table: :users, on_delete: :nullify }
    add_column :chat_messages, :recipient_name, :string, limit: 60
    add_column :chat_messages, :recipient_game_master, :boolean, default: false, null: false
  end
end
