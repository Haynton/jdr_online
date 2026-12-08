# The bar of a game room as one person sees it (GameRoom#tool_groups): its tools in groups, each group under a short
# name, by role (decision: the game master manages the whole table, a player has their own sheet). A tool with nothing
# in it is left out, and a group left without a tool too, its name with it (« Bibliothèque » of a player of « Plateau
# libre », which has no rule sheets). A plain Ruby object, read once per page
class GameRoomTools
  # The bar of the room (maquette C, decision of 26 November). The initiative roll will join the panel of the dice
  # (decision); the budget of an encounter and the prices of what is paid without being carried (the inn, a hireling)
  # (decision of 5 December: the rules and the prices in one panel « Référence », its tabs, so that the bar is shorter)
  # only when the template declares them (TemplateCopy#encounters, #rule_sheets, #price_lists)
  GAME_MASTER_GROUPS = {
    "map" => %w[maps map_editor], "library" => %w[npcs items grimoire encounter reference jukebox],
    "dice" => %w[dice]
  }.freeze
  # A player's sheet in its tools (decision of 26 November: every piece of information of the sheet has its panel):
  # their character, in its window (with their inventory, skills, features and the rest of their sheet in its tabs,
  # SHEET_TABS), their spells, and the rules they read too (decision of 28 November: playing the game, combat, the
  # glossary)
  PLAYER_GROUPS = {
    "sheet" => %w[character spells], "library" => %w[rules], "dice" => %w[dice]
  }.freeze
  # The parts of a player's sheet read as tabs of « Ma fiche » after « En jeu » (decision of Anthony, 4 December: one
  # panel for the sheet, the card at the bottom of the room opening it; 5 December: a window on the model of that of a
  # creature, the inventory in it, the spells kept apart, their deck already shows and changes them; 6 December: the
  # spells as a tab too, « Sorts », its cards in piles, spell_cards)
  SHEET_TABS = %w[inventory spell_cards skills features details].freeze
  COMING_SOON_PANELS = %w[].freeze
  # The tools that open a mode of the room instead of a panel: the map editor of the board (decision of 29 November:
  # the bar of tools and the tools that build the map of the map editor, over the board)
  MODE_TOOLS = %w[map_editor].freeze
  # The tools that open a page in the window of the room instead of a panel: every spell of the table, read as cards
  # (decision of Anthony, 6 December: « le grimoire entier », in the window of « Changer mes sorts »,
  # GameTables::GrimoiresController)
  WINDOW_TOOLS = %w[grimoire].freeze

  def initialize(game_room)
    @game_room = game_room
    @game_table = game_room.game_table
  end

  def groups
    @groups ||= declared_groups.transform_values { |panels| panels - missing_panels }
                               .reject { |_, panels| panels.empty? }
  end

  def panels
    groups.values.flatten - MODE_TOOLS - WINDOW_TOOLS
  end

  # Those of SHEET_TABS this player's sheet has, in their order; none for the game master
  def sheet_tabs
    return [] if @game_room.game_master?

    SHEET_TABS - missing_panels
  end

  # Those of SHEET_TABS the sheet of this character has: the window of a player's character the game master opens
  # (game_tables/character_sheets/_window)
  def sheet_tabs_of(character)
    missing = missing_character_panels(character)
    missing << "inventory" unless table_offers_catalog?
    missing << "skills" unless skills_rows?(character)
    SHEET_TABS - missing
  end

  def opens_a_mode?(tool)
    MODE_TOOLS.include?(tool)
  end

  def opens_a_window?(tool)
    WINDOW_TOOLS.include?(tool)
  end

  def coming_soon?(panel)
    COMING_SOON_PANELS.include?(panel)
  end

  private

  def declared_groups
    @game_room.game_master? ? GAME_MASTER_GROUPS : PLAYER_GROUPS
  end

  def missing_panels
    @missing_panels ||= @game_room.game_master? ? game_master_missing : player_missing
  end

  # The items only when the table has some to give (TablePreparation#offers_catalog?: none for « Plateau libre »)
  def game_master_missing
    missing = []
    missing << "items" unless table_offers_catalog?
    missing << "grimoire" unless Catalogs::TableCatalog.new(@game_table).entries("spell").exists?
    missing << "encounter" if @game_table.encounters.blank?
    missing << "reference" if @game_table.rule_sheets.empty? && @game_table.price_lists.empty?
    missing
  end

  # « Sorts » for a character without spells, « Compétences » for a template without abilities nor bonus rows,
  # « Capacités » for options that name no features, « Inventaire » for a table without items
  def player_missing
    missing = []
    missing << "inventory" unless table_offers_catalog?
    missing << "skills" unless skills_rows?(@game_room.own_character)
    missing << "rules" if @game_room.rule_sheets.empty?
    missing + missing_character_panels(@game_room.own_character)
  end

  def missing_character_panels(character)
    return %w[spells spell_cards features] if character.nil?

    missing = []
    missing.push("spells", "spell_cards") if character.spells.blank?
    missing << "features" if CharacterSheets::Features.new(character).call.empty?
    missing
  end

  # « Compétences » shows the abilities, then the bonus rows (decision of Anthony, 6 December)
  def skills_rows?(character)
    character&.sheet_fields.to_a.any? { |field| %w[ability bonus].include?(field["type"]) }
  end

  def table_offers_catalog?
    TablePreparation.new(@game_table).offers_catalog?
  end
end
