# The panel of the turn (decisions of 3 December): what the fighter whose turn it is has for its turn, block by
# block. A player sees it above the strip, on the turn of their character or of one of its companions
# (game_rooms/_turn_panel); the game master in the quick sheet of the fighter whose turn it is
module TurnPanelHelper
  # In their order, each shown when the token answers its question: what is left of its actions (the template's), then
  # of its moves. Later: the windows of the actions (attack, spell, item), from the cards of the mock-up
  BLOCKS = [
    { partial: "game_rooms/turn_panel/actions", shown_if: :turn_actions_counted_on_its_turn? },
    { partial: "game_rooms/turn_panel/movement", shown_if: :moves_counted_on_its_turn? }
  ].freeze
  # The actions of the turn, one token each, side by side (decision of Anthony, 4 December: in a well of the colour of
  # the fields, the one left read as the tab chosen of a segmented control), its name alone (decision of Anthony: a
  # diamond inside said the state twice and took room). Left, a gold token (its contour brass at 70 %: 3.7 on the card
  # in light); used, only its dashed contour, its name muted and struck out
  TURN_ACTIONS_ROW_CLASSES = "grid grid-cols-2 gap-1.5 sm:grid-cols-4".freeze
  TURN_ACTION_CELL_SHAPE = "flex h-8 w-full min-w-0 items-center justify-center rounded-lg border px-1.5 " \
                           "text-[11px] font-semibold whitespace-nowrap"
  TURN_ACTION_CELL_CLASSES = {
    left: "#{TURN_ACTION_CELL_SHAPE} border-brass/70 bg-primary-soft text-primary-soft-ink",
    spent: "#{TURN_ACTION_CELL_SHAPE} border-dashed border-field-line text-muted line-through"
  }.freeze
  # A token that is a button: the hand, and its contour or its fill stronger when hovered
  TURN_ACTION_BUTTON_CLASSES = {
    left: "#{TURN_ACTION_CELL_CLASSES[:left]} cursor-pointer transition-colors hover:border-brass",
    spent: "#{TURN_ACTION_CELL_CLASSES[:spent]} cursor-pointer transition-colors hover:bg-surface-raised hover:text-ink"
  }.freeze
  # A square that opens a window of the turn (« Attaquer », « Sorts », « Actions », « Objets »), set apart from the
  # squares of the panels of the card by a gold contour and a line between them (decision of Anthony, 4 December: « un
  # trait pour séparer, bord doré »; bigger buttons with their names took too much room). Brass at 70 %, as the
  # actions left above them
  TURN_DRAWER_BUTTON_CLASSES = [
    ButtonsHelper::BUTTON_BASE_CLASSES, "size-10 border border-brass/70 bg-surface text-ink",
    "hover:border-brass hover:bg-surface-raised"
  ].join(" ").freeze
  TURN_TOOLS_SEPARATOR_CLASSES = "mx-0.5 h-8 w-px self-center bg-field-line".freeze
  TURN_ACTION_METHODS = { left: :post, spent: :delete }.freeze
  TURN_ACTION_TITLE_KEYS = {
    left: "game_rooms.turn_panel.actions.mark_used", spent: "game_rooms.turn_panel.actions.give_back"
  }.freeze

  # The token whose turn it is, when the turns run and this player plays it: their character or one of its companions
  def player_turn_token(game_room)
    return if game_room.game_master?

    turn_by_turn = game_room.game_table.turn_by_turn
    token = turn_by_turn.current_board_token if turn_by_turn&.running?
    token if token&.movable_by?(game_room.participation)
  end

  def turn_panel_blocks(token)
    BLOCKS.select { |block| token.public_send(block[:shown_if]) }.pluck(:partial)
  end

  def turn_panel_title(token)
    return t("game_rooms.turn_panel.your_turn") unless token.character.companion?

    t("game_rooms.turn_panel.companion_turn", name: token.character.name)
  end

  # The quick sheet of the fighter whose turn it is: the panel of the turn of the game master
  def turn_sheet?(game_room, group)
    game_room.game_master? && combat_running?(game_room) && combat_current?(game_room, group)
  end

  # A number of cells in the distance of the template (« 4,5 m »)
  def turn_panel_distance(token, cells)
    grid = token.character.game_table.grid
    distance = number_with_precision(cells * grid["cell_length"].to_d, precision: 1, strip_insignificant_zeros: true)
    t("game_rooms.board.move_distance", distance:, unit: grid["unit"])
  end

  def turn_movement_percent(token)
    allowance = token.allowance_cells
    allowance.positive? ? 100 * token.remaining_cells / allowance : 0
  end

  def turn_actions_row_classes
    TURN_ACTIONS_ROW_CLASSES
  end

  # A cell of an action: left, a button that marks it used, for the player as for the game master; used, a button that
  # gives it back for the game master alone, else its name, struck out for a screen reader by « utilisée »
  def turn_action_cell(token, turn_action, game_master:)
    return turn_action_button(token, turn_action, :left) unless token.turn_action_spent?(turn_action["key"])
    return turn_action_button(token, turn_action, :spent) if game_master

    tag.span(class: TURN_ACTION_CELL_CLASSES[:spent]) do
      safe_join([turn_action["label"], tag.span(t("game_rooms.turn_panel.actions.used"), class: "sr-only")])
    end
  end

  # Its name for a screen reader, its state with it once used: the tooltip stays a hint (« Jouée ? Un clic… »)
  def turn_action_name(turn_action, state)
    state == :left ? turn_action["label"] : "#{turn_action['label']}#{t('game_rooms.turn_panel.actions.used')}"
  end

  private

  def turn_action_button(token, turn_action, state)
    options = { method: TURN_ACTION_METHODS.fetch(state), class: TURN_ACTION_BUTTON_CLASSES.fetch(state),
                form: { class: "contents" }, title: t(TURN_ACTION_TITLE_KEYS.fetch(state)),
                aria: { label: turn_action_name(turn_action, state) } }
    button_to(turn_action_path(token, turn_action, state), options) { turn_action["label"] }
  end

  # Marked used by a POST, given back by a DELETE on the action itself
  def turn_action_path(token, turn_action, state)
    game_table = token.character.game_table
    return game_table_board_token_turn_actions_path(game_table, token, key: turn_action["key"]) if state == :left

    game_table_board_token_turn_action_path(game_table, token, turn_action["key"])
  end
end
