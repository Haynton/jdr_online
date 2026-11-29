# The page of a creation in steps (a table: GameTableCreationHelper, a character: CharacterSheets::CreationHelper): the
# band of the steps across the whole width (shared/_steps_band), then the content (game_tables/_creation_page)
module StepsBandHelper
  # Tonal colors only: a filled plaque is kept for buttons
  STEP_MARKER_CLASSES = {
    # A thin ring in the color of the check, as on the GM badge: the tonal background alone barely showed on the band
    done: "bg-primary-soft text-primary-soft-ink ring-1 ring-inset ring-primary-soft-ink/50",
    current: "bg-primary-soft text-primary-soft-ink ring-2 ring-primary-soft-ink",
    upcoming: "border border-field-line text-muted",
    coming_soon: "border border-dashed border-field-line text-muted"
  }.freeze
  # Beyond it, the labels of the other steps show from 1280 px only (step_label_classes)
  MAX_STEPS_WITH_LABELS = 4

  # The page around a step: band, the rendered band of the steps; the block is captured here, while the page is
  # still the current template, so that its short translation keys (t(".title")) are looked up for the page and
  # not for the partial (same as auth_card). flush_top: the content touches the band (a cover from edge to edge)
  # back_path: the creation of a table and the template editor on the whole screen (layouts/table_creation): the way
  # back as a diamond on the left of the band (back_label: « Mes tables » by default, « Mes modèles »), instead of the
  # navigation of the app
  def steps_page(band:, flush_top: false, back_path: nil, back_label: nil, &)
    content = capture(&)
    content_for(:full_width_page) do
      render "game_tables/creation_page", band: band, flush_top: flush_top, content: content, back_path: back_path,
                                          back_label: back_label || t("game_tables.creation_page.back")
    end
  end

  # On the whole screen (full_screen: the creation of a table), the content scrolls under the band and its bar of
  # buttons stays at its bottom (creation_actions_bar_classes): no room under it
  def creation_main_classes(flush_top, full_screen: false)
    # Wider sides on a large screen (64 px from 1024 px): the content kept away from the edges of the screen
    return "overflow-y-auto px-4 sm:px-8 lg:px-16 #{flush_top ? 'pt-20' : 'pt-28'}" if full_screen

    "px-4 pb-12 sm:px-8 #{'pt-8' unless flush_top}".squish
  end

  # A cover from edge to edge on the whole screen: it runs up under the band, which floats over it (the room of the
  # band, 80 px, taken back above it and added inside), from edge to edge across the wider sides of a large screen
  def cover_under_band_classes
    "-mt-20 pt-28 lg:-mx-16 lg:px-16"
  end

  # « ‹ Mes tables » of the creation of a table on the whole screen: a diamond and small capitals, like a menu of a game
  CREATION_BACK_LINK_CLASSES = %w[
    group inline-flex shrink-0 items-center gap-2 rounded-lg py-1 pr-2 text-xs font-semibold tracking-widest text-ink
    uppercase transition-colors hover:text-brass
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze

  def creation_back_link_classes
    CREATION_BACK_LINK_CLASSES
  end

  # The bar of the buttons of a step on the whole screen, always in sight at the bottom of the content that scrolls,
  # like the steps of a character (game_tables/character_steps/_actions); a little more room under the buttons than
  # above them, away from the bottom of the screen
  CREATION_ACTIONS_BAR_CLASSES = %w[
    sticky bottom-0 z-10 -mx-4 mt-auto flex flex-wrap items-center justify-end gap-3 bg-page
    px-4 pt-4 pb-6 sm:-mx-8 sm:px-8 sm:pb-8 lg:-mx-16 lg:px-16
  ].join(" ").freeze

  def creation_actions_bar_classes
    CREATION_ACTIONS_BAR_CLASSES
  end

  # A link looks like one: its label in ink, "Change" or "Open" under it in the color of links, a background when
  # hovered, a little transparent over a cover (only ink on surface-raised: muted falls under 4.5 in the light theme).
  # The negative margins keep the marker in line with the other steps; wider on the right, where the label would touch
  # the edge. While the label is hidden (step_label_classes), the round alone: the same space on both sides (decision:
  # the hover was wider on the right of an empty place)
  def step_link_classes(step, step_count = 0)
    return "flex items-center gap-2" unless step[:path]

    side_classes = if step_count > MAX_STEPS_WITH_LABELS
                     "-mr-1.5 pr-1.5 xl:mr-0 xl:pr-3"
                   else
                     "-mr-1.5 pr-1.5 lg:mr-0 lg:pr-3"
                   end
    "-my-1.5 -ml-1.5 flex items-center gap-2 rounded-lg py-1.5 pl-1.5 #{side_classes} hover:bg-surface-raised/60"
  end

  # The other steps show their label from 1024 px (under it, « Préparer ma campagne » ran out of the band); on a band
  # of more than four steps (the creation of a character), only from 1280 px: under it, five to seven labels and
  # their "Change" ran past the edge of the screen (at 800 px, the summary was cut off). Hidden, a label stays for
  # screen readers. The current step shows its own, except on a phone in a band of more than four steps: six or seven
  # rounds and one label overflowed 375 px, widening the page (a window opened on it was off centre). The title of the
  # page says it
  def step_label_classes(step, step_count = 0)
    long_band = step_count > MAX_STEPS_WITH_LABELS
    return "font-semibold text-ink #{'max-sm:sr-only' if long_band}".strip if step[:state] == :current

    hidden_classes = long_band ? "max-xl:sr-only" : "max-lg:sr-only"
    "#{step[:path] ? 'text-ink' : 'text-muted'} #{hidden_classes}"
  end

  # Tighter on a phone for a band of more than four steps: seven rounds hold in 343 px
  def steps_band_classes(step_count)
    step_count > MAX_STEPS_WITH_LABELS ? "flex items-center gap-1 sm:gap-3" : "flex items-center gap-1.5 sm:gap-3"
  end

  # Under the label: "Change" for a step done, "Open" for a later one reached already, "Soon" for a later milestone
  def step_note(step)
    return t("shared.steps_band.coming_soon") if step[:state] == :coming_soon
    return unless step[:path]

    t(step[:state] == :done ? "shared.steps_band.change" : "shared.steps_band.open")
  end

  def step_note_classes(step)
    step[:path] ? "block text-xs font-medium text-link" : "block text-xs"
  end

  def step_marker_classes(state)
    STEP_MARKER_CLASSES.fetch(state)
  end

  def step_aria(state)
    state == :current ? { current: "step" } : {}
  end

  # The state of a step for the one being filled in: done before it, upcoming after it
  def step_state(index, current_index)
    return :current if index == current_index

    index < current_index ? :done : :upcoming
  end
end
