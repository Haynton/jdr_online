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
  # The actions of the turn, in a line of words after a counter of those left (« 3/4 »), without a title (decision of
  # Anthony, 5 December: the gold tokens read as four buttons of action, « toujours peu compréhensible »; choice « un
  # compteur sans titre », then « avec une petite case à cocher devant les mots », « dans le style de notre DA »: the
  # diamond of the choices of the creation pages, character_steps/_option_skills). Left, an empty gold diamond and its
  # name in ink, a link underline when hovered; used, the diamond full, the name muted and struck out. A dot between
  # two names at first, then spread across the card (« on organise ça joliment maintenant dans la card »)
  # The blocks close together, one short line each, without a frame (decision of Anthony, 5 December: « on organise
  # ça joliment », then « ça prend trop de place […] chaque pixel cache un peu plus la carte »): what it is in a first
  # column of one width (« 3/4 », « Déplacement »), so that the actions start where the bar of the moves starts
  TURN_BLOCKS_CLASSES = "flex flex-col gap-1".freeze
  TURN_BLOCK_CLASSES = "grid grid-cols-[4.5rem_minmax(0,1fr)] items-center gap-x-3".freeze
  TURN_ACTIONS_ROW_CLASSES = "flex min-w-0 flex-wrap items-center justify-between gap-x-3 text-xs font-semibold".freeze
  TURN_ACTION_CELL_SHAPE = "flex h-6 items-center gap-1.5 whitespace-nowrap".freeze
  TURN_ACTION_BOX_SHAPE = "size-2.5 shrink-0 rotate-45 rounded-[2px] border border-brass".freeze
  TURN_ACTION_BOX_CLASSES = {
    left: TURN_ACTION_BOX_SHAPE,
    spent: "#{TURN_ACTION_BOX_SHAPE} bg-brass"
  }.freeze
  TURN_ACTION_CELL_CLASSES = {
    left: "#{TURN_ACTION_CELL_SHAPE} text-ink",
    spent: "#{TURN_ACTION_CELL_SHAPE} text-muted line-through"
  }.freeze
  # A name that is a button: the hand, underlined when hovered (a used one, in ink again: it can be given back)
  TURN_ACTION_BUTTON_CLASSES = {
    left: "#{TURN_ACTION_CELL_CLASSES[:left]} cursor-pointer underline-offset-4 hover:underline",
    spent: "#{TURN_ACTION_CELL_CLASSES[:spent]} cursor-pointer hover:text-ink"
  }.freeze
  # A square that opens a window of the turn (« Attaquer », « Sorts », « Actions », « Objets »), set apart from the
  # squares of the panels of the card by a gold contour and a line between them (decision of Anthony, 4 December: « un
  # trait pour séparer, bord doré »; bigger buttons with their names took too much room). In the gold tonal of the
  # buttons « attention », what to click first on this turn, for a player and for the game master (decision of
  # Anthony, 5 December: « le style du bouton pourrait montrer que c'est ce qu'il faut cliquer en priorité »; their
  # names do not fit beside each other), the squares of the panels in secondary after the line
  TURN_DRAWER_BUTTON_CLASSES = [
    ButtonsHelper::BUTTON_BASE_CLASSES, "size-10", ButtonsHelper::BUTTON_VARIANT_CLASSES.fetch(:attention)
  ].join(" ").freeze
  # Hidden on a phone, where the actions leave the card for their island (TURN_ACTIONS_ON_PHONE_CLASSES)
  TURN_TOOLS_SEPARATOR_CLASSES = "mx-0.5 h-8 w-px self-center bg-field-line max-md:hidden".freeze
  # The squares of the actions of the turn on a phone: out of the card at the top of the screen, in their own island at
  # the top left, the settings and the way out at the top right (decision of Anthony, 5 December), the same size as
  # their island (game_rooms/_top_bar: squares of 32 px, 4 px inside, 12 px from the edges; « les tailles des îlots en
  # haut ne sont pas harmonisées »)
  TURN_ACTIONS_ON_PHONE_CLASSES = %w[
    max-md:fixed max-md:top-3 max-md:left-3 max-md:z-40 max-md:gap-1 max-md:rounded-xl max-md:border
    max-md:border-line max-md:bg-surface max-md:p-1 max-md:shadow-lg max-md:[&_a]:size-8 max-md:[&_button]:size-8
  ].join(" ").freeze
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

  def turn_blocks_classes
    TURN_BLOCKS_CLASSES
  end

  def turn_block_classes
    TURN_BLOCK_CLASSES
  end

  # « 3/4 »: how many are left, out of all those the template declares
  def turn_actions_counter(token)
    left = token.turn_actions.count { |turn_action| !token.turn_action_spent?(turn_action["key"]) }
    t("game_rooms.turn_panel.actions.counter", left: left, total: token.turn_actions.size)
  end

  # A cell of an action: left, a button that marks it used, for the player as for the game master; used, a button that
  # gives it back for the game master alone, else its name, struck out for a screen reader by « utilisée »
  def turn_action_cell(token, turn_action, game_master:)
    return turn_action_button(token, turn_action, :left) unless token.turn_action_spent?(turn_action["key"])
    return turn_action_button(token, turn_action, :spent) if game_master

    tag.span(class: TURN_ACTION_CELL_CLASSES[:spent]) do
      safe_join([turn_action_box(:spent), turn_action["label"],
                 tag.span(t("game_rooms.turn_panel.actions.used"), class: "sr-only")])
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
    button_to(turn_action_path(token, turn_action, state), options) do
      safe_join([turn_action_box(state), turn_action["label"]])
    end
  end

  # The box before its name: drawn, never a check box of its own (the button around it is the control)
  def turn_action_box(state)
    tag.span(class: TURN_ACTION_BOX_CLASSES.fetch(state), aria: { hidden: true })
  end

  # Marked used by a POST, given back by a DELETE on the action itself
  def turn_action_path(token, turn_action, state)
    game_table = token.character.game_table
    return game_table_board_token_turn_actions_path(game_table, token, key: turn_action["key"]) if state == :left

    game_table_board_token_turn_action_path(game_table, token, turn_action["key"])
  end
end
