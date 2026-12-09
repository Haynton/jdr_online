# A row of buttons in one rail (decision D1 of 8 December, docs/prototypes/turn-card-handoff.md): the rail of the theme
# selector, buttons that act instead of choices. The chosen one in the gold tone of the « attention » buttons
module SegmentedButtonsHelper
  RAIL_SHAPE_CLASSES = "inline-flex w-fit gap-1 rounded-lg p-[3px] ring-1 ring-inset".freeze
  # attention: the gold tone of the « attention » buttons, for the actions the page puts first (the game master's
  # « Agir » and « Demander un jet »); the one in use on the surface, the gold being taken
  RAIL_TONE_CLASSES = {
    field: "bg-field ring-field-line/25",
    attention: "bg-primary-soft ring-chosen-line [&>button]:text-primary-soft-ink " \
               "[&>button:hover]:bg-primary-soft-ink/10 " \
               "[&>button:is([aria-pressed=true],[aria-expanded=true])]:bg-surface"
  }.freeze
  RAIL_CLASSES = "#{RAIL_SHAPE_CLASSES} #{RAIL_TONE_CLASSES.fetch(:field)}".freeze
  # 34 px: with the padding of the rail, as high as the buttons of the site (40 px)
  BUTTON_CLASSES = %w[
    inline-flex h-8.5 items-center gap-1.5 rounded-md px-2.5 text-xs font-semibold whitespace-nowrap text-ink
    transition-colors hover:bg-surface/60
    aria-pressed:bg-primary-soft aria-pressed:font-bold aria-pressed:text-primary-soft-ink aria-pressed:shadow-sm
    aria-pressed:ring-1 aria-pressed:ring-chosen-line aria-pressed:ring-inset
    aria-expanded:bg-primary-soft aria-expanded:font-bold aria-expanded:text-primary-soft-ink aria-expanded:shadow-sm
    aria-expanded:ring-1 aria-expanded:ring-chosen-line aria-expanded:ring-inset
    disabled:cursor-default disabled:opacity-50 disabled:hover:bg-transparent
  ].join(" ").freeze
  # On a phone the icon alone, its text kept for screen readers and in the tooltip
  ICON_ONLY_ON_PHONE_CLASSES = "max-md:w-10 max-md:justify-center max-md:px-0".freeze

  # segmented_buttons(label: "Agir") { segmented_button(…) + segmented_button(…) }
  def segmented_buttons(label:, spec: nil, tone: :field, &buttons)
    tag.div(capture(&buttons), class: "#{RAIL_SHAPE_CLASSES} #{RAIL_TONE_CLASSES.fetch(tone)}", role: "group",
                               aria: { label: }, data: spec_tag(spec))
  end

  # pressed: the one in use (written by the server, so a morphing keeps it), or aria: { expanded: } for one that
  # opens a panel; spec: its data-spec name; the other options go to the button (disabled, title, class, data)
  def segmented_button(label:, icon: nil, pressed: false, icon_only_on_phone: false, **options)
    render "shared/segmented_button", label:, icon:, icon_only_on_phone:,
                                      options: segmented_button_options(options, pressed:)
  end

  private

  def segmented_button_options(options, pressed:)
    spec = options.delete(:spec)
    aria = options.fetch(:aria) { { pressed: } }
    options.merge(type: "button", aria:, data: { **options.fetch(:data, {}), **spec_tag(spec) })
  end
end
