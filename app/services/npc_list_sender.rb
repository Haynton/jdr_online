# The list « PNJ et ennemis » of the game room drawn again on the page of the game master, the only one who sees it:
# after a creature of the bestiary was copied into the table by the editor of the room (GameMaps::CreaturesController,
# Anthony's report of 2 December: its token was on the map, but the creature was missing from the panel)
class NpcListSender
  LIST_ID = "game-room-npc-list".freeze

  # For the game master: the list of the creatures, and what play changed on each (SharesCreatureVitals)
  def self.current_streams(game_room, _shown)
    return [] unless game_room.game_master?

    game_table = game_room.game_table
    list = { action: :replace, target: LIST_ID, partial: "game_rooms/panels/npc_list",
             locals: { game_table:, npcs: game_table.npcs } }
    vitals = game_table.npcs.map { |character| { streams: "game_tables/npcs/vitals_streams", locals: { character: } } }
    [list, *vitals]
  end

  def initialize(game_table)
    @game_table = game_table
  end

  def call
    @game_table.in_its_language do
      Turbo::StreamsChannel.broadcast_replace_to(
        @game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
        target: LIST_ID,
        partial: "game_rooms/panels/npc_list",
        locals: { game_table: @game_table, npcs: @game_table.npcs }
      )
    end
  end
end
