# The characters of a table in the tab « Mise en scène » of the map editor (map_templates/_token_tools), by section,
# like the panel of the game room (decision of 30 November): the characters of the players (finished), the characters
# of the game master one of a kind (one token a map, Character#one_of_a_kind?), those put as copies (each line says
# its kind), the creatures of the bestiary that the table offers, then the events of its game (its traps)
module MapTokenGroupsHelper
  MapTokenGroups = Struct.new(:players, :one_of_a_kind, :copies, :creatures, :events, keyword_init: true)

  def map_token_groups(game_table)
    one_of_a_kind, copies = game_table.npcs.partition(&:one_of_a_kind?)
    MapTokenGroups.new(
      players: room_token_players(game_table),
      one_of_a_kind: one_of_a_kind, copies: copies,
      creatures: Catalogs::TableCatalog.new(game_table).entries("monster").to_a,
      events: game_table.map_events
    )
  end

  # The finished characters of the players, with who plays them: in the editor, and in the group « Joueurs » of the
  # panel « Jetons » of the game room (game_rooms/panels/_player_tokens)
  def room_token_players(game_table)
    game_table.characters.pc.complete.includes(participation: :user).order(:name)
  end
end
