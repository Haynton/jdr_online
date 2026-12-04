class AddUndoneAtToChatMessages < ActiveRecord::Migration[8.1]
  def change
    add_column :chat_messages, :undone_at, :datetime
  end
end
