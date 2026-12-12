module ButtonsHelper
  BUTTON_BASE_CLASSES = %w[
    inline-flex items-center justify-center gap-2 font-semibold transition-colors
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
    disabled:cursor-not-allowed disabled:opacity-50
  ].join(" ").freeze

  BUTTON_VARIANT_CLASSES = {
    primary: "border-transparent bg-primary text-primary-ink hover:bg-primary-hover",
    secondary: "border border-line bg-surface text-ink hover:bg-surface-raised",
    quiet: "border-transparent bg-transparent text-ink hover:bg-surface-raised",
    # An action waiting for the user (apply changes to characters already made): gold tonal, like the game master
    # badge, never the filled plate of primary. Its gold border (chosen-line) keeps its shape visible on the page
    # (above 3)
    attention: "border border-chosen-line bg-primary-soft text-primary-soft-ink hover:bg-primary-soft/70",
    # Filled, like primary: an outlined red button did not stand out enough in the light theme
    danger: "border-transparent bg-danger text-white hover:bg-danger-hover"
  }.freeze

  # Every button is 40 px high, whatever its size (decision: two heights side by side looked unfinished).
  # compact: narrower sides only.
  # compact_icon: a 40 px square for a button that only shows an icon (its name in aria-label).
  # arrow: a 32 px square, the arrows of a row that scrolls sideways (decision of 28 November, Anthony's request: at
  # 40 px they weighed more than the titles beside them), an exception to the 40 px.
  # close: a 32 px square, the cross of a window (4 December, Anthony's request: a smaller cross and a lower header
  # leave more room to the window), another exception; its round follows the corner it sits in (--close-radius, set by
  # its window: the corner minus the space between them), 8 px elsewhere.
  # row: 32 px high, a button on each line of a long list (« Donner » in the panel « Objets »; decision of Anthony,
  # 5 December: at 40 px the button towered over its line, which one it belonged to was hard to tell), the third; as
  # wide as its words, to leave room to the name of its line
  # hero: the one call of the banner of the home page (Anthony's request, 7 December), the only one larger: 48 px high
  # on a phone, 56 px from 768 px
  # window and window_icon: every button of a window, a panel or a card of the room, 32 px like all its controls
  # (WindowControlsHelper; decision of Anthony, 9 December), its words never on two lines. Every control of a window
  # has the same sides, 12 px and a border, so a row of them shares its width alike (WindowControlsHelper::ROW_CLASSES)
  BUTTON_SIZE_CLASSES = {
    normal: "h-10 rounded-lg px-4 text-sm",
    compact: "h-10 rounded-lg px-3 text-sm",
    compact_icon: "size-10 rounded-lg",
    arrow: "size-8 rounded-lg",
    close: "size-8 rounded-[var(--close-radius,0.5rem)]",
    row: "h-8 rounded-lg px-2.5 text-xs",
    hero: "h-12 rounded-lg px-5 text-sm md:h-14 md:px-7 md:text-base",
    window: "h-8 min-w-0 rounded-lg border px-3 text-[13px] whitespace-nowrap",
    window_icon: "size-8 rounded-lg"
  }.freeze

  def button_classes(variant, size: :normal, full_width: false)
    classes = [BUTTON_BASE_CLASSES, BUTTON_VARIANT_CLASSES.fetch(variant), BUTTON_SIZE_CLASSES.fetch(size)]
    classes << "w-full" if full_width
    classes.join(" ")
  end
end
