# The characters of a table in the tab « Mise en scène » of the map editor (map_templates/_token_tools), by section:
# the characters of the players (finished), the non-player characters with the companions (each line says its kind),
# the enemies of the table, the creatures of the bestiary that the table offers, then the events of its game (its traps)
module MapTokenGroupsHelper
  MapTokenGroups = Struct.new(:players, :npcs, :enemies, :creatures, :events, keyword_init: true)

  def map_token_groups(game_table)
    enemies, npcs = game_table.npcs.partition(&:monster?)
    MapTokenGroups.new(
      players: game_table.characters.pc.complete.includes(participation: :user).order(:name),
      npcs: npcs, enemies: enemies,
      creatures: Catalogs::TableCatalog.new(game_table).entries("monster").to_a,
      events: game_table.map_events
    )
  end
end
