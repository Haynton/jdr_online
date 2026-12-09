# The small windows of the turn (family A of the mockup turn-bottom.html): « Attaquer », « Actions », « Objets » and
# « Réaction », 320 px, beside the card of the player (above the card of the game master's « Agir »), the board
# left in use behind them, moved by their title; on a phone, the whole width above the card
module TurnWindowsHelper
  PLAYER_ANCHOR = "#game-room-player-turn-card".freeze
  PLAYING_CARD = "#{PLAYER_ANCHOR}[data-player-turn-card=playing]".freeze
  WINDOW_CLASSES = %w[
    fixed z-40 m-0 max-h-[calc(100dvh-2rem)] flex-col overflow-hidden rounded-2xl border border-line bg-surface
    p-0 text-ink shadow-lg outline-none open:flex max-md:w-[calc(100vw-1rem)]
  ].join(" ").freeze
  # 320 px beside its anchor, or as wide as a player's card above it: the game master's window of actions, which is
  # that card
  WIDTH_CLASSES = { "left" => "w-80", "above" => "w-128" }.freeze
  # Its title, 40 px, a line under it with a gold diamond in its middle; held by the hand to move the window
  # (window_drag_controller.js; the hand rather than the cross of « move », decision of Anthony, 8 December).
  # Its cross and its links, 4 px from the corner of 16 px, round by 12 px so that both curves follow each other
  HEAD_CLASSES = %w[
    relative flex h-10 shrink-0 touch-none items-center border-b border-line pr-1 pl-3
    md:cursor-grab md:active:cursor-grabbing [&>a]:rounded-xl [&>button]:rounded-xl
  ].join(" ").freeze
  TITLE_CLASSES = "min-w-0 flex-1 truncate text-sm leading-[normal] font-bold text-ink".freeze
  BODY_CLASSES = "flex min-h-0 flex-1 flex-col gap-2 overflow-y-auto px-3 pt-2.5 pb-2.5".freeze
  # The last line of the window, no band: a line comes back only when the body above scrolls (mockup, 8 December)
  FOOT_CLASSES = "relative flex shrink-0 items-center gap-2 px-3 pb-3".freeze
  # What to do now, in gold tone at the top of the body (« Cliquez sur le plateau une créature allumée. »)
  NEXT_STEP_CLASSES = %w[
    flex items-center gap-2 rounded-lg bg-primary-soft px-2.5 py-2 text-[13px] leading-[1.35] font-semibold
    text-primary-soft-ink
  ].join(" ").freeze
  LEGEND_CLASSES = "mb-1 text-[10px] leading-[normal] font-semibold tracking-[0.06em] text-muted uppercase".freeze
  # One choice on a line of 28 px, its hollow diamond filled in gold once chosen (a radio button, sr-only peer, inside)
  TILE_CLASSES = %w[
    group/tile relative flex min-h-7 cursor-pointer items-center gap-1.5 rounded-lg border border-line bg-surface px-2
    py-0.5
    text-xs leading-[1.2] font-medium text-ink transition-colors not-has-checked:hover:border-field-line
    has-checked:border-chosen-line has-checked:bg-primary-soft has-checked:font-semibold
    has-checked:text-primary-soft-ink has-disabled:cursor-not-allowed has-disabled:opacity-50
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # What a tile says on its right (« 1,5 m », « Action utilisée »)
  TILE_SIDE_CLASSES = "ml-auto pl-2 text-[11px] font-medium whitespace-nowrap text-muted " \
                      "group-has-checked/tile:text-primary-soft-ink".freeze
  # Three choices in a row (the mode of the d20), 28 px, the gold diamond under the one chosen
  SEGMENT_CLASSES = %w[
    relative flex min-h-7 cursor-pointer items-center justify-center rounded-lg border border-line px-1 py-0.5
    text-center text-[11px] leading-tight font-medium text-ink transition-colors
    not-has-checked:hover:border-field-line has-checked:border-chosen-line has-checked:bg-primary-soft
    has-checked:font-semibold has-checked:text-primary-soft-ink
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The target chosen on the board, its name and its distance in a gold pill
  AIMED_CLASSES = %w[
    flex min-h-7 items-center gap-1.5 rounded-lg border border-chosen-line bg-primary-soft px-2.5 text-xs
    text-primary-soft-ink has-focus-visible:outline-2 has-focus-visible:outline-offset-2
    has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # « Bonus… », a link beside the button of the foot, which unfolds what is seldom chosen
  MORE_CLASSES = "inline-flex items-center gap-1 py-1 text-xs leading-3.5 font-semibold text-link " \
                 "hover:underline".freeze
  # A choice that acts at once (« Prendre en main », a form of its own): the look of a tile, as a button
  BUTTON_TILE_CLASSES = %w[
    flex min-h-7 w-full items-center gap-1.5 rounded-lg border border-line bg-surface px-2 py-0.5 text-left text-xs
    leading-[1.2] font-medium text-ink transition-colors hover:not-disabled:border-field-line
    disabled:cursor-not-allowed disabled:opacity-50
  ].join(" ").freeze
  # The hollow diamond before the name of a tile (the mockup's .tile::before)
  TILE_DIAMOND_CLASSES = "size-1.5 shrink-0 rotate-45 rounded-[1.5px] ring-[1.5px] ring-field-line ring-inset".freeze
  WINDOW_ACTIONS = %w[
    turbo:frame-load->frame-dialog#open close->frame-dialog#empty turbo:submit-end->frame-dialog#closeOnSuccess
    turbo:before-cache@document->frame-dialog#close keydown.esc@window->frame-dialog#closeWithEscape
    resize@window->frame-dialog#place room-board:aimed@window->frame-dialog#place pointerdown->window-drag#start
  ].join(" ").freeze

  # The action of the turn a choice spends, in its short word when the template has one (« Bonus »)
  def turn_window_action_name(game_table, key)
    turn_action = game_table.turn_actions.find { |candidate| candidate["key"] == key } || {}
    turn_action["short"] || turn_action["label"]
  end

  # On the right of a choice greyed: « Action utilisée »
  def turn_window_spent_text(game_table, key)
    t("game_rooms.turn_windows.spent", action: turn_window_action_name(game_table, key))
  end

  # side: "left" of the card of the player, « above » the card of the game master. during_the_turn: a window of the
  # player's turn, closed once it is over (frame_dialog_controller.js, openWhile)
  def turn_window(id:, frame:, anchor: PLAYER_ANCHOR, side: "left", during_the_turn: false)
    tag.dialog(id:, tabindex: "-1", class: "#{WINDOW_CLASSES} #{WIDTH_CLASSES.fetch(side)}",
               aria: { labelledby: "#{id}-title" },
               data: { turbo_prefetch: "false", controller: "frame-dialog window-drag",
                       frame_dialog_modal_value: "false", frame_dialog_anchor_value: anchor,
                       frame_dialog_open_while_value: (PLAYING_CARD if during_the_turn),
                       frame_dialog_side_value: side, action: WINDOW_ACTIONS }) do
      turbo_frame_tag frame, class: "flex min-h-0 flex-1 flex-col", data: { frame_dialog_target: "frame" }
    end
  end
end
