# The sections of the window of the settings of a table (GameTables::TableSettingsController), in the order of its
# menu: what the table is (general), who plays (players), then its rules by theme, and the functions of the AI to come.
# A section of rules the template does not offer is left out (a template without levels has no rules of the
# characters nor of their progression). A plain Ruby object: the list depends on the template of the table
class TableSettingsSections
  ALL = %w[general players characters progression game ai].freeze
  # The sections whose form saves the table; the players save through their own actions (invitations, link)
  EDITABLE = %w[general characters progression game].freeze

  def initialize(game_table)
    @game_table = game_table
  end

  def to_a
    ALL.select { |section| offered?(section) }
  end

  def include?(section)
    to_a.include?(section)
  end

  def editable?(section)
    EDITABLE.include?(section) && include?(section)
  end

  def offered?(section)
    case section
    when "characters" then @game_table.asks_starting_level?
    when "progression" then progression_rules?
    when "game" then game_rules?
    else true
    end
  end

  # A rule of the levels after the first: the progression, their hit points, their feats, the multiclassing
  def progression_rules?
    return false unless @game_table.asks_starting_level?

    %w[progression_method hit_point_method].any? { |rule| @game_table.rule_methods(rule).any? } ||
      @game_table.asks_feats? || @game_table.asks_multiclassing?
  end

  # A rule of the game room: the weight carried, the encounters read on the board, and for every template the dice
  # typed by hand (manual_dice_rolls): the section Partie is always offered
  def game_rules?
    true
  end
end
