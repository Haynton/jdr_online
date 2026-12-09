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
    token.character.pc? && (game_table.general_actions.any? || game_table.improvised_action.present? ||
                            token.character.stances.any?)
  end

  # The stances its character may take, as tiles after the general actions: the rage, none while one lasts
  def general_action_stances_of(token)
    character = token.character
    character.active_stance ? [] : character.stances
  end

  # « Bonus · reste 3 » like Second Wind, « Bonus utilisée » once its action is spent
  def general_action_stance_side_text(token, stance)
    game_table = token.character.game_table
    key = stance["turn_action"]
    return turn_window_spent_text(game_table, key) if key && token.turn_action_spent?(key)

    cost = key ? turn_window_action_name(game_table, key) : t("game_tables.board_tokens.general_actions.new.free")
    left = token.character.resource(stance["resource"]).left
    t("game_tables.board_tokens.general_actions.new.uses_left", cost:, count: left)
  end

  # The general actions of its template it may take: one paid by a resource (Second Wind) only with that resource
  def general_actions_of(token)
    character = token.character
    character.game_table.general_actions.select do |action|
      action["resource"].nil? || character.resource(action["resource"])
    end
  end

  # Every action the window offers is greyed: the button stays, greyed, saying why
  def general_actions_spent?(token)
    improvised = token.character.game_table.improvised_action
    general_actions_of(token).all? { |action| general_action_unavailable?(token, action) } &&
      general_action_stances_of(token).all? { |stance| token.character.stance_refusal(stance) } &&
      (improvised.nil? || token.turn_action_spent?(improvised["turn_action"]))
  end

  # Its action of the turn used, or no use of its resource left
  def general_action_unavailable?(token, action)
    return true if action["turn_action"] && token.turn_action_spent?(action["turn_action"])

    general_action_uses_left(token, action)&.zero? || false
  end

  # On the right of its line, what it spends (decision of Anthony, 8 December: no badge, but the cost seen without a
  # pointer): « Action bonus », « Action utilisée » once spent, « Bonus · reste 1 » for one paid by a resource
  def general_action_side_text(token, action, spent:)
    game_table = token.character.game_table
    key = action["turn_action"]
    return turn_window_spent_text(game_table, key) if spent && key && token.turn_action_spent?(key)

    cost = key ? turn_window_action_name(game_table, key) : t("game_tables.board_tokens.general_actions.new.free")
    left = general_action_uses_left(token, action)
    left ? t("game_tables.board_tokens.general_actions.new.uses_left", cost:, count: left) : cost
  end

  # Its help and what it spends, or why it is greyed: « Gagne un second déplacement. · Action »
  def general_action_tooltip(token, action, spent:)
    [action["help"].presence, general_action_tooltip_cost(token, action, spent:)].compact.join(" · ")
  end

  def general_action_tooltip_cost(token, action, spent:)
    scope = "game_tables.board_tokens.general_actions.new"
    return t("#{scope}.no_use_left") if general_action_uses_left(token, action)&.zero?
    return t("#{scope}.spent") if spent

    general_action_cost(token.character.game_table, action["turn_action"]) ||
      t("game_tables.board_tokens.general_actions.new.free")
  end

  def general_action_uses_left(token, action)
    return unless action["resource"]

    token.character.resource(action["resource"])&.left.to_i
  end

  def general_action_cost(game_table, key)
    game_table.turn_actions.find { |turn_action| turn_action["key"] == key }&.fetch("label")
  end
end
