# The small windows of the turn (family A of the mockup turn-bottom.html): « Attaquer », « Actions », « Objets » and
# « Réaction », 320 px, beside the card of the player (above the card of the game master's « Agir »), the board
# left in use behind them, moved by their title; on a phone, the whole width above the card
module TurnWindowsHelper
  PLAYER_ANCHOR = "#game-room-story-card, #game-room-player-turn-card".freeze
  WINDOW_CLASSES = %w[
    fixed z-40 m-0 max-h-[calc(100dvh-2rem)] w-80 flex-col overflow-hidden rounded-2xl border border-line bg-surface
    p-0 text-ink shadow-lg outline-none open:flex max-md:w-[calc(100vw-1rem)]
  ].join(" ").freeze
  # Its title, 40 px, a line under it with a gold diamond in its middle; held to move the window
  # (window_drag_controller.js)
  HEAD_CLASSES = %w[
    relative flex h-10 shrink-0 touch-none items-center border-b border-line pr-1 pl-3 md:cursor-move
  ].join(" ").freeze
  TITLE_CLASSES = "min-w-0 flex-1 truncate text-sm leading-[normal] font-bold text-ink".freeze
  WINDOW_ACTIONS = %w[
    turbo:frame-load->frame-dialog#open close->frame-dialog#empty turbo:submit-end->frame-dialog#closeOnSuccess
    turbo:before-cache@document->frame-dialog#close keydown.esc@window->frame-dialog#closeWithEscape
    resize@window->frame-dialog#place pointerdown->window-drag#start
  ].join(" ").freeze

  # side: "left" of the card of the player, « above » the card of the game master
  def turn_window(id:, frame:, anchor: PLAYER_ANCHOR, side: "left")
    tag.dialog(id:, tabindex: "-1", class: WINDOW_CLASSES, aria: { labelledby: "#{id}-title" },
               data: { turbo_prefetch: "false", controller: "frame-dialog window-drag",
                       frame_dialog_modal_value: "false", frame_dialog_anchor_value: anchor,
                       frame_dialog_side_value: side, action: WINDOW_ACTIONS }) do
      turbo_frame_tag frame, class: "flex min-h-0 flex-1 flex-col", data: { frame_dialog_target: "frame" }
    end
  end
end
