# The list « PNJ et ennemis » of the game room drawn again on the page of the game master, the only one who sees it:
# after a creature of the bestiary was copied into the table by the editor of the room (GameMaps::CreaturesController,
# Anthony's report of 2 December: its token was on the map, but the creature was missing from the panel)
class NpcListSender
  def initialize(game_table)
    @game_table = game_table
  end

  def call
    @game_table.in_its_language do
      Turbo::StreamsChannel.broadcast_replace_to(
        @game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
        target: "game-room-npc-list",
        partial: "game_rooms/panels/npc_list",
        locals: { game_table: @game_table, npcs: @game_table.npcs }
      )
    end
  end
end
