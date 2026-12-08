# The window « Actions » of the card of a player's turn (game_tables/board_tokens/general_actions/new): the general
# actions of the template in tiles (« Foncer », « Esquiver »...), their help and the action of the turn each spends in
# the tooltip, then the improvised one, in the words of the player (the tiles of TurnWindowsHelper)
module GeneralActionsHelper
  FRAME = "turn-general-actions".freeze
  # The look of the other text areas (TextInput), two lines in the small window: a sentence or two for the game master
  IMPROVISED_FIELD_CLASSES = (
    (SimpleFormFieldClasses::INPUT.split - TextInput::FIXED_HEIGHT_CLASSES) +
    TextInput::TEXTAREA_CLASSES.split + %w[min-h-14 py-1.5 text-xs]
  ).join(" ").freeze

  # The button « Actions » of the card of the turn: a player's character of a template that declares them
  def general_actions_offered?(token)
    game_table = token.character.game_table
    token.character.pc? && (game_table.general_actions.any? || game_table.improvised_action.present?)
  end

  # Every action of the turn they would spend is used: the button stays, greyed, saying why
  def general_actions_spent?(token)
    general_action_costs(token.character.game_table).all? { |key| token.turn_action_spent?(key) }
  end

  # The actions of the turn the window may spend
  def general_action_costs(game_table)
    (game_table.general_actions + [game_table.improvised_action].compact).pluck("turn_action").uniq
  end

  # On the right of its line, what it spends (decision of Anthony, 8 December: no badge, but the cost seen without a
  # pointer): « Action bonus », « Action utilisée » once spent
  def general_action_side_text(game_table, action, spent:)
    key = action["turn_action"]
    spent ? turn_window_spent_text(game_table, key) : turn_window_action_name(game_table, key)
  end

  # Its help and what it spends, or why it is greyed: « Gagne un second déplacement. · Action »
  def general_action_tooltip(game_table, action, spent:)
    [action["help"].presence, general_action_tooltip_cost(game_table, action, spent:)].compact.join(" · ")
  end

  def general_action_tooltip_cost(game_table, action, spent:)
    return t("game_tables.board_tokens.general_actions.new.spent") if spent

    general_action_cost(game_table, action["turn_action"])
  end

  def general_action_cost(game_table, key)
    game_table.turn_actions.find { |turn_action| turn_action["key"] == key }&.fetch("label")
  end
end
