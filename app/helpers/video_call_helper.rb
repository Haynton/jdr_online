# The classes of the video call of the game room (game_rooms/_video, game_rooms/_video_call_buttons), apart from those
# of the cameras themselves (GameRoomHelper::VIDEO_CLASSES): what changes once someone is in the call
module VideoCallHelper
  # On a place in the call: its microphone cut, a small red round in its top right corner (the name stays bottom left)
  VIDEO_MICROPHONE_OFF_CLASSES = %w[
    absolute top-1 right-1 hidden size-5 items-center justify-center rounded-full bg-error-bg text-error-ink
    in-data-microphone-off:flex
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
