# The window « Actions » of the card of a player's turn (game_tables/board_tokens/general_actions/new, decisions of
# 4 December): the general actions of the template in tiles (« Foncer », « Esquiver »...), each with the action of the
# turn it spends and its help, then the improvised one, in the words of the player. The tiles of « Demander un jet »
# and « Attaquer » (RollRequestDialogHelper), one same art direction for the choices of the room
module GeneralActionsHelper
  FRAME = "turn-general-actions".freeze
  # A tile: the action of the turn it spends, small and gold, over its name and its help
  TILE_CLASSES = %w[
    flex min-w-0 cursor-pointer flex-col items-start gap-0.5 rounded-lg border border-line bg-surface px-3 py-2
    text-left text-[13px] leading-tight text-ink transition-colors not-has-checked:hover:border-field-line
    has-checked:border-brass has-checked:bg-primary-soft has-checked:text-primary-soft-ink
    has-disabled:cursor-not-allowed has-disabled:opacity-50 has-disabled:hover:border-line
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  TILES_GRID_CLASSES = "grid grid-cols-1 gap-1.5 sm:grid-cols-2".freeze
  COST_CLASSES = "text-[11px] font-semibold tracking-wide text-brass uppercase".freeze
  # The look of the other text areas (TextInput), a little lower: a sentence or two for the game master
  IMPROVISED_FIELD_CLASSES = (
    (SimpleFormFieldClasses::INPUT.split - TextInput::FIXED_HEIGHT_CLASSES) +
    TextInput::TEXTAREA_CLASSES.split + %w[min-h-20]
  ).join(" ").freeze

  # The button « Actions » of the card of the turn: a player's character of a template that declares them
  def general_actions_offered?(token)
    game_table = token.character.game_table
    token.character.pc? && (game_table.general_actions.any? || game_table.improvised_action.present?)
  end

  # Every action of the turn they would spend is used: the button stays, greyed, saying why
  def general_actions_spent?(token)
    game_table = token.character.game_table
    costs = (game_table.general_actions + [game_table.improvised_action].compact).pluck("turn_action").uniq
    costs.all? { |key| token.turn_action_spent?(key) }
  end

  # « Action », in the words of the template
  def general_action_cost(game_table, key)
    game_table.turn_actions.find { |turn_action| turn_action["key"] == key }&.fetch("label")
  end
end
