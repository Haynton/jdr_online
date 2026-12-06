# The window « Actions » of the card of a player's turn (game_tables/board_tokens/general_actions/new, decisions of
# 4 December): the general actions of the template in tiles (« Foncer », « Esquiver »...), each with the action of the
# turn it spends and its help, then the improvised one, in the words of the player. The tiles of « Demander un jet »
# and « Attaquer » (RollRequestDialogHelper), one same art direction for the choices of the room
module GeneralActionsHelper
  FRAME = "turn-general-actions".freeze
  # How a tile of a choice of the windows of the turn shows it is chosen, unavailable or focused (an item of
  # « Inventaire » too, laid out in a line)
  TILE_STATE_CLASSES = %w[
    relative min-w-0 cursor-pointer rounded-lg border border-line bg-surface px-3 py-2 text-left text-[13px]
    leading-tight
    text-ink transition-colors not-has-checked:hover:border-field-line
    has-checked:border-chosen-line has-checked:bg-primary-soft has-checked:text-primary-soft-ink
    has-disabled:cursor-not-allowed has-disabled:opacity-50 has-disabled:hover:border-line
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # A tile: its name, the action of the turn it spends in a pill at the top right (badge_classes(:cost)), its help
  TILE_CLASSES = "flex flex-col items-start gap-0.5 #{TILE_STATE_CLASSES}".freeze
  TILES_GRID_CLASSES = "grid grid-cols-1 gap-1.5 sm:grid-cols-2".freeze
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
    general_action_costs(token.character.game_table).all? { |key| token.turn_action_spent?(key) }
  end

  # The actions of the turn the window may spend
  def general_action_costs(game_table)
    (game_table.general_actions + [game_table.improvised_action].compact).pluck("turn_action").uniq
  end

  # Every choice costs the same (« Fantasy héroïque »: an Action each, decision of Anthony, 4 December): the cost is
  # said once, next to the title of the window, rather than on each tile
  def one_general_action_cost?(game_table)
    general_action_costs(game_table).one?
  end

  # « Action », in the words of the template
  def general_action_cost(game_table, key)
    game_table.turn_actions.find { |turn_action| turn_action["key"] == key }&.fetch("label")
  end
end
