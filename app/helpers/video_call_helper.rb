# The classes of the video call of the game room (game_rooms/_video, game_rooms/_video_call_buttons), apart from those
# of the cameras themselves (GameRoomHelper::VIDEO_CLASSES): what changes once someone is in the call
module VideoCallHelper
  # A place in the call: the group of its buttons, and a dashed golden frame while its person talks in an aside
  VIDEO_PLACE_CALL_CLASSES = %w[
    group/place data-aside:outline-2 data-aside:outline-offset-2 data-aside:outline-brass data-aside:outline-dashed
  ].join(" ").freeze
  # On a place in the call, in its top right corner (the name stays bottom left): its microphone cut, a small red
  # round; a crossed speaker when one no longer hears them (for oneself only)
  VIDEO_MICROPHONE_OFF_CLASSES = %w[
    hidden size-5 items-center justify-center rounded-full bg-error-bg text-error-ink in-data-microphone-off:flex
  ].join(" ").freeze
  VIDEO_SILENCED_CLASSES = %w[
    hidden size-5 items-center justify-center rounded-full bg-well/80 text-ink in-data-silenced:flex
  ].join(" ").freeze
  # The small menu of a place of someone else, top left, in the call only: shown when the place is hovered or reached
  # with the keyboard, always on a touch screen (no hover there)
  VIDEO_PERSON_MENU_BUTTON_CLASSES = %w[
    absolute top-1 left-1 hidden size-6 cursor-pointer items-center justify-center rounded-md bg-well/80 text-ink
    opacity-0 transition-opacity group-hover/place:opacity-100 group-focus-within/place:opacity-100
    pointer-coarse:opacity-100 group-data-[call=on]/video:inline-flex
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The menu itself, a popover over everything (the places cut what overflows them), placed under its place by
  # video_call_controller.js
  VIDEO_PERSON_MENU_CLASSES = %w[
    inset-auto m-0 w-60 rounded-xl border border-line bg-surface p-1 text-ink shadow-lg
  ].join(" ").freeze
  # One line of the menu; pressed (aria-pressed), it says how to undo it
  VIDEO_PERSON_MENU_ITEM_CLASSES = %w[
    group/item flex w-full cursor-pointer items-center gap-2 rounded-lg px-3 py-2 text-left text-sm text-ink
    hover:bg-surface-raised disabled:cursor-default disabled:opacity-50 disabled:hover:bg-transparent
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # « Rejoindre la visio », in the same corner of one's own place while out of the call: golden, like an action that
  # waits for the person (the button :attention), pulsing while the call opens
  VIDEO_JOIN_BUTTON_CLASSES = %w[
    absolute top-1 right-1 hidden size-7 cursor-pointer items-center justify-center rounded-md bg-primary-soft
    text-primary-soft-ink ring-1 ring-brass group-data-[call=off]/video:inline-flex
    group-data-[call=joining]/video:inline-flex group-data-[call=joining]/video:animate-pulse
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # One's microphone or camera in the call: a button of the pill, red while it is cut (aria-pressed)
  VIDEO_TOGGLE_BUTTON_CLASSES = [
    GameRoomHelper::ISLAND_HEADER_BUTTON_CLASSES, "group/toggle aria-pressed:bg-error-bg aria-pressed:text-error-ink"
  ].join(" ").freeze
end
