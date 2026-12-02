# Who is in the game room of their table (decision of 1 December: the chat says when someone comes in or leaves). The
# room of each person says it is still open every few seconds (room_seen_at, GameTableChannel); seen 15 seconds ago or
# more, they have left (RoomPresences): a refresh of the page, a short cut of the network do not count
class AddRoomPresenceToParticipations < ActiveRecord::Migration[8.1]
  def change
    add_column :participations, :room_seen_at, :datetime
    add_column :participations, :in_room, :boolean, default: false, null: false
  end
end
