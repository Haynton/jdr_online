# The game room of a table as one person sees it, from their participation: the tools of its bar, in groups and by
# role (decision: the game master manages the whole table, a player has their own sheet), the party everyone sees,
# and what each panel reads. The page itself only checks that the person is at the table (GameTablesController#show);
# a player never gets what this object keeps for the game master, the panels are not merely hidden
class GameRoom
  # The parts of the room that are still simulated in the page of the game master (nothing saved, nothing shared: the
  # board and its placing, the turn by turn, the quick sheet that changes hit points and conditions), shown in
  # development and in the tests only (decision of 26 November: a player online never meets a feature that forgets
  # what it did). docs/salle-de-jeu.md says what each one needs to be wired
  def self.preview_features?
    Rails.env.local?
  end

  attr_reader :participation

  delegate :game_table, :game_master?, to: :participation

  def initialize(participation)
    @participation = participation
  end

  # The last lines of the feed of the table, the oldest first (the chat); the hidden rolls for the game master only
  def chat_feed
    ChatMessage.feed_of(game_table, game_master: game_master?, reader: participation.user)
  end

  # The bar of the room, its tools in groups (GameRoomTools)
  delegate :panels, :opens_a_mode?, :coming_soon?, to: :tools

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

  # Who may roll initiative from the panel « Dés »: the game master for the NPCs and enemies of the table (decision:
  # each player rolls their own), a player for their own finished character (DiceRolls::InitiativeRecorder checks
  # it again)
  def initiative_characters
    return game_table.npcs.to_a if game_master?

    [participation.character].compact.reject(&:draft?)
  end

  # The characters the game master may give an item to (the panel « Objets »): the finished characters of the
  # players; none for a player
  def gift_receivers
    game_master? ? party.reject(&:draft?) : []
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

  def tools
    @tools ||= GameRoomTools.new(self)
  end
end
