# The classes of the video call of the game room (game_rooms/_video, game_rooms/_video_call_buttons), apart from those
# of the cameras themselves (GameRoomHelper::VIDEO_CLASSES): what changes once someone is in the call
module VideoCallHelper
  # One's own place hidden or shown, in the pill: pressed, it is hidden (the eye crossed out), in the colour of the pill
  # (not red: nothing is cut for the others)
  VIDEO_OWN_PLACE_BUTTON_CLASSES = [
    GameRoomHelper::ISLAND_HEADER_BUTTON_CLASSES, "group/toggle aria-pressed:bg-surface-raised aria-pressed:text-ink"
  ].join(" ").freeze
  # The four sizes of the cameras in the settings: a segmented choice as wide as its line, each name on one line
  # (Anthony's request: « Très grande » went on two lines when narrow, and the choice did not fill its line when wide);
  # two by two in a narrow window of the settings, four side by side from 384 px of settings (a container query)
  VIDEO_SIZES_CLASSES = %w[
    grid w-full shrink-0 grid-cols-2 gap-1 rounded-lg bg-field p-1 @sm:grid-cols-4 @xl:w-auto
  ].join(" ").freeze
  VIDEO_SIZE_CLASSES = %w[
    inline-flex h-8 items-center justify-center rounded-md px-3 text-sm whitespace-nowrap text-ink transition-colors
    hover:bg-surface/60 aria-pressed:bg-surface aria-pressed:font-semibold aria-pressed:shadow-sm
  ].join(" ").freeze
  # A volume: its slider and its value beside it, as wide as the lists of the settings
  VIDEO_VOLUME_CLASSES = "flex items-center gap-3 #{GameTableCreationHelper::WIDE_SETTING_CONTROL_CLASSES}".freeze
  VIDEO_VOLUME_VALUE_CLASSES = "w-12 shrink-0 text-right text-sm text-ink tabular-nums".freeze
  # The list of the camera or of the microphone, in its line of the settings (wide_setting_line_classes)
  DEVICE_LIST_CLASSES = "relative #{GameTableCreationHelper::WIDE_SETTING_CONTROL_CLASSES}".freeze
  # « +2 » after the line of the cameras when more than 7 people are at the table: a small square of 40 px, centred
  # beside the places (Anthony's request: as high as the places, it took too much room); it opens the call in the
  # middle (where everyone shows)
  VIDEO_MORE_PLACES_CLASSES = %w[
    flex size-10 shrink-0 cursor-pointer items-center justify-center text-xs font-semibold text-ink
    hover:bg-surface-raised focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The line of the cameras and that button side by side; in the middle, the places alone (the button is hidden there)
  VIDEO_LINE_CLASSES = "flex max-w-full items-center gap-2 group-data-[size=stage]/video:contents".freeze
  # The name on a place, bottom left. With its camera on, smaller and lighter at every size but in the middle, and
  # without « MJ » or « Aparté » (Anthony's requests of 1 December: the name hid much of the camera, at any size); kept
  # for screen readers there. On a small place, smaller still
  VIDEO_NAME_CLASSES = %w[
    absolute bottom-1 left-1 flex max-w-[calc(100%-0.5rem)] items-center gap-1 rounded bg-well/80 px-1 text-[11px]
    leading-4 font-medium text-ink group-data-[size=stage]/video:bottom-2 group-data-[size=stage]/video:left-2
    group-data-[size=stage]/video:text-sm in-data-camera-on:bottom-0.5 in-data-camera-on:left-0.5
    in-data-camera-on:bg-well/55 in-data-camera-on:px-0.5 in-data-camera-on:text-[10px] in-data-camera-on:leading-3
    group-data-[size=small]/video:in-data-camera-on:text-[9px]
    group-data-[size=stage]/video:in-data-camera-on:bottom-2 group-data-[size=stage]/video:in-data-camera-on:left-2
    group-data-[size=stage]/video:in-data-camera-on:px-1 group-data-[size=stage]/video:in-data-camera-on:text-xs
    group-data-[size=stage]/video:in-data-camera-on:leading-4
  ].join(" ").freeze
  # « MJ » and « Aparté » beside the name: read only by screen readers on a place with its camera on, but in the middle
  VIDEO_NAME_EXTRA_CLASSES = %w[
    shrink-0 in-data-camera-on:sr-only group-data-[size=stage]/video:in-data-camera-on:not-sr-only
  ].join(" ").freeze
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
  # video_call_controller.js, or above it when the screen has no room under it (the places in the middle), always
  # inside the screen
  VIDEO_PERSON_MENU_CLASSES = %w[
    inset-auto m-0 w-60 rounded-xl border border-line bg-surface p-1 text-ink shadow-lg
  ].join(" ").freeze
  # One line of the menu; pressed (aria-pressed), it says how to undo it
  VIDEO_PERSON_MENU_ITEM_CLASSES = %w[
    group/item flex w-full cursor-pointer items-center gap-2 rounded-lg px-3 py-2 text-left text-sm text-ink
    hover:bg-surface-raised disabled:cursor-default disabled:opacity-50 disabled:hover:bg-transparent
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # « Rejoindre », first in the pill under the cameras while out of the call (decision of 1 December: on one's own
  # place it covered the name), as tall as the buttons of the pill; golden like an action that waits for the person
  # (the button :attention), pulsing while the call opens
  VIDEO_JOIN_BUTTON_CLASSES = %w[
    hidden h-7 shrink-0 cursor-pointer items-center gap-1.5 rounded-md bg-primary-soft px-2.5 text-[13px]
    font-semibold text-primary-soft-ink transition-colors hover:bg-primary-soft/80
    group-data-[call=off]/video:inline-flex group-data-[call=joining]/video:inline-flex
    group-data-[call=joining]/video:pointer-events-none group-data-[call=joining]/video:animate-pulse
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # One's microphone or camera in the call: a button of the pill, red while it is cut (aria-pressed)
  VIDEO_TOGGLE_BUTTON_CLASSES = [
    GameRoomHelper::ISLAND_HEADER_BUTTON_CLASSES, "group/toggle aria-pressed:bg-error-bg aria-pressed:text-error-ink"
  ].join(" ").freeze
end
