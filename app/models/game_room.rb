# The game room of a table as one person sees it, from their participation: the tools of its bar, in groups and by
# role (decision: the game master manages the whole table, a player has their own sheet), the party everyone sees,
# and what each panel reads. The page itself only checks that the person is at the table (GameTablesController#show);
# a player never gets what this object keeps for the game master, the panels are not merely hidden
class GameRoom
  attr_reader :participation

  delegate :game_table, :game_master?, to: :participation

  def initialize(participation, combat_roster: nil)
    @participation = participation
    @combat_roster = combat_roster
  end

  # Shared by the strips drawn for everyone at the same moment (TurnByTurns::StripSender), else this room's own
  def combat_roster
    @combat_roster ||= CombatStrip::Roster.new(game_table)
  end

  # The number of the last message of each of its two streams (LiveStreamJournal): read before the room is drawn, so
  # that a message sent while it is drawn is asked again by the page, never missed
  def stream_positions
    @stream_positions ||= {
      table: LiveStreamMessage.last_position(GameTableChannel.stream_name_for(game_table)),
      own: LiveStreamMessage.last_position(own_stream_name)
    }
  end

  # The last lines of the feed of the table, the oldest first (the chat); the hidden rolls for the game master only
  def chat_feed
    ChatMessage.feed_of(game_table, game_master: game_master?, reader: participation.user)
  end

  def board_map
    game_table.board_map_seen_by(game_master: game_master?)
  end

  # The bar of the room, its tools in groups (GameRoomTools)
  delegate :panels, :sheet_tabs, :sheet_tabs_of, :opens_a_mode?, :opens_a_window?, :coming_soon?, to: :tools

  def tool_groups
    tools.groups
  end

  # The sections of the window of the settings of the game (decision: a window, like the settings of the app), in the
  # order of its menu: the rules for the game master only, and only with a template that has them
  def settings_sections
    sections = %w[participants rules video display]
    sections.delete("rules") unless game_master? && game_table.asks_starting_level?
    sections
  end

  # The characters of the players, finished or still being made, by name: the party, seen by everyone at the table
  def party
    game_table.characters.pc.includes(participation: :user, avatar_attachment: :blob).order(:name)
  end

  # A player's own character while the turn by turn waits for its roll (TurnByTurns::AwaitedInitiative): the panel
  # « Dés » then offers its initiative. None for the game master: the server rolls the creatures
  def initiative_characters
    return [] if game_master?

    TurnByTurns::AwaitedInitiative.new(game_table).characters.select { |character| character == participation.character }
  end

  # Who an item of a player's character may be handed to (game_rooms/_item_handover_dialog; decision of Anthony,
  # 6 December), by group, an empty group left out: for the game master, the finished characters of the other players,
  # then the creatures still standing (gift_creatures); for its player, whoever is within reach (HandOverReach)
  def item_receiver_groups(giver)
    return groups_of(HandOverReach.new(giver).characters) unless game_master?

    players = party.reject { |character| character.draft? || character == giver }
    { players: players, creatures: gift_creatures }.select { |_group, characters| characters.any? }
  end

  # Who its player may give coins of its purse to: whoever is within reach and keeps the same coins
  def coin_receivers(giver)
    coins = giver.currency_fields.pluck("key")
    HandOverReach.new(giver).characters.select do |character|
      (coins - character.currency_fields.pluck("key")).empty?
    end
  end

  # The characters the game master may give an item to (the panel « Objets »): the finished characters of the
  # players; none for a player
  def gift_receivers
    game_master? ? party.reject(&:draft?) : []
  end

  # The creatures an item may be given to as well (decision of Anthony, 5 December: each has its own sheet, so its
  # own inventory): the NPCs, enemies and companions of the table, by name, the defeated left out
  def gift_creatures
    return [] unless game_master?

    game_table.npcs.includes(avatar_attachment: :blob).reject(&:defeated?).sort_by(&:name)
  end

  # Who may receive an item, by group (the window « Donner »): the players, then the creatures; an empty group left out
  def gift_groups
    { players: gift_receivers.to_a, creatures: gift_creatures }.select { |_group, characters| characters.any? }
  end

  # The video call needs a LiveKit server (VideoCalls::Server); without one, the places show the people of the table
  # without their cameras
  def video_call_available?
    VideoCalls::Server.configured?
  end

  # The name of a person in the call, the same for their place on the page and in the room of LiveKit
  def video_identity(participation)
    VideoCalls::AccessToken.identity_of(participation)
  end

  # The people of the table in the video call: the game master, then the players who have accepted, by the name the
  # table knows them by (Participation#played_name)
  def video_participations
    game_table.participations.accepted.includes(:character, user: { avatar_attachment: :blob })
              .sort_by { |participation| [participation.game_master? ? 0 : 1, participation.played_name.downcase] }
  end

  # The rule sheets of the panel « Règles »: all of them for the game master, only those the template shows to the
  # players for a player
  def rule_sheets
    sheets = game_table.rule_sheets
    game_master? ? sheets : sheets.select { |sheet| sheet["players"] == true }
  end

  # The character of a player, nil while they have none
  def own_character
    participation.character unless game_master?
  end

  def npcs
    game_master? ? game_table.npcs : Character.none
  end

  def game_maps
    game_master? ? game_table.game_maps.with_attached_image : GameMap.none
  end

  # The items the table offers (its catalog: the template's, changed, removed or added for the table), by name
  def items
    return CatalogEntry.none unless game_master?

    Catalogs::TableCatalog.new(game_table).entries("item").where.not("properties ? 'applies_to'").reorder(:name)
  end

  # The magic the game master may put on an item when giving it (Catalogs::Enchantments)
  def enchantments
    return [] unless game_master?

    Catalogs::Enchantments.new(game_table).all
  end

  private

  def groups_of(characters)
    { players: characters.select(&:pc?), creatures: characters.reject(&:pc?) }.select { |_group, found| found.any? }
  end

  def tools
    @tools ||= GameRoomTools.new(self)
  end

  def own_stream_name
    return GameTableChannel.stream_name_for(game_table, game_master_only: true) if game_master?

    GameTableChannel.stream_name_for(game_table, participation:)
  end
end
