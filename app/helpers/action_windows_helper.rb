# The window of the game master's actions for one fighter of the turns (game_tables/board_tokens/action_windows/show),
# above his card (game_rooms/_game_master_turn_bottom)
module ActionWindowsHelper
  DIALOG_ID = "game-room-action-window".freeze
  FRAME = "game-room-action-window-frame".freeze
  DOCK_ID = "game-room-game-master-dock".freeze
  TOKEN_PLACEHOLDER = "__TOKEN__".freeze
  # What is left of the turn, the chips of the mockup (mini-economy): a pill of 22 px, its diamond in gold while
  # left; used, struck out and muted, its diamond full, a click gives it back
  CHIP_SHAPE = %w[
    inline-flex h-5.5 cursor-pointer items-center gap-1 rounded-full border border-line px-1.5 text-[10.5px]
    font-medium whitespace-nowrap transition-colors hover:border-field-line
  ].join(" ").freeze
  CHIP_CLASSES = { left: "#{CHIP_SHAPE} text-ink", spent: "#{CHIP_SHAPE} text-muted line-through" }.freeze
  # What is left of its moves, a chip of the same shape: its footprint, not a bar (as on the card of a player)
  WALK_CHIP_CLASSES = "inline-flex h-5.5 items-center gap-1 rounded-full border border-line px-1.5 text-[10.5px] " \
                      "font-semibold whitespace-nowrap text-ink tabular-nums".freeze
  CHIP_DIAMOND_SHAPE = "size-1.5 shrink-0 rotate-45 rounded-[1.5px] border-[1.5px]".freeze
  CHIP_DIAMOND_CLASSES = {
    left: "#{CHIP_DIAMOND_SHAPE} border-brass", spent: "#{CHIP_DIAMOND_SHAPE} border-muted bg-muted"
  }.freeze

  # « joue » for the one whose turn it is, « réaction » for a creature picked while another plays
  def action_window_moment(token)
    t(token.its_turn? ? "action_windows.plays" : "action_windows.reacts", scope: "game_tables.board_tokens")
  end

  # Its address for any token, the id written by the page (act_window_controller.js)
  def action_window_url_template(game_table)
    game_table_board_token_action_window_path(game_table, TOKEN_PLACEHOLDER)
  end

  # A chip marks its action used or gives it back, in the short word of the template (« Bonus »)
  def action_window_chip(token, turn_action)
    state = token.turn_action_spent?(turn_action["key"]) ? :spent : :left
    options = { method: TurnPanelHelper::TURN_ACTION_METHODS.fetch(state), class: CHIP_CLASSES.fetch(state),
                form: { class: "contents" }, title: t(TurnPanelHelper::TURN_ACTION_TITLE_KEYS.fetch(state)),
                aria: { label: turn_action_name(turn_action, state) } }
    button_to(turn_action_path(token, turn_action, state), options) do
      safe_join([tag.span(class: CHIP_DIAMOND_CLASSES.fetch(state), aria: { hidden: true }),
                 turn_action["short"] || turn_action["label"]])
    end
  end
end
