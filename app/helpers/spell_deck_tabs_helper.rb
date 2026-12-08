# The tabs of the levels of the deck of spells of a player (game_rooms/_spell_deck, SpellDecksHelper), set on the top
# edge of their card like the dividers of a binder, and the levels of slot its big card offers (decisions of Anthony,
# 4 December): a tab is a radio button « slot » of the form of the deck; it shows the pile of its level, and while a
# big card is open it is the slot that will be spent
module SpellDeckTabsHelper
  # A tab of the levels, set on the top edge of the card of the player like the dividers of a binder (decisions of
  # Anthony, 4 December: « Niv. N » and its slots floating on three lines read badly; « des onglets sur la card
  # principale »; then « coller les onglets », the ends flush with the card): one strip from one side of the card to
  # the other (TAB_STRIP_CLASSES), the tabs side by side, a line between them. A tab: a hidden radio button, its level,
  # under it one diamond a slot, filled while left. The others stand back (the ground of the page, darker than the
  # card in both themes); the one chosen takes the ground of the card and melts into it (its bottom line in the colour
  # of the card, over the border of the card), a line of gold on top. Chosen, it shows the cards of its level; while a
  # big card is open, it is the slot that will be spent, those that cannot pay it faded.
  # The strip: as wide as the card, its border carried on (the deck is placed inside the border of the card: 2 px
  # more), the top corners of the card; translate-y-px lays it on the border of the card
  TAB_STRIP_CLASSES = %w[
    flex w-[calc(100%+2px)] translate-y-px items-stretch overflow-hidden rounded-t-xl border border-b-0 border-line
  ].join(" ").freeze
  # A tab that cannot pay the spell of the big card: its level and its diamonds faded, never its ground (« bug onglets
  # deviennent transparents », Anthony, 4 December: the board showed through it)
  LEVEL_TAB_CLASSES = %w[
    flex h-12 min-w-0 cursor-pointer flex-col items-center justify-center gap-1.5 border-b border-line
    not-first-of-type:border-l bg-page text-ink tabular-nums transition-colors
    hover:bg-surface-raised has-checked:border-b-surface has-checked:bg-surface
    has-checked:shadow-[inset_0_2px_0_var(--color-brass)] has-checked:hover:bg-surface
    has-disabled:cursor-not-allowed has-disabled:*:opacity-40 has-disabled:hover:bg-page
    has-focus-visible:outline-2 has-focus-visible:-outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The width of a tab (decisions of Anthony, 4 December: one level alone was stretched across the card; then « plus
  # de place au 1 qui a 4 emplacements, pour éviter le trou après le 9 »): the cantrips 64 px for their word whole; a
  # number as wide as its diamonds (44 px at least), then the tabs share the room of the strip, up to 64 px each, far
  # before the empty ground (grow 100 against 1): what is left once they are 64 px goes to it (TAB_FILLER_CLASSES).
  # The ground lays its left line over the one of « Changer mes sorts » (-mr-px): no double line once it is empty.
  # « Changer mes sorts », the last divider, an icon alone
  TAB_WIDTH_CLASSES = {
    true => "w-16 flex-none text-xs font-semibold",
    false => "min-w-11 max-w-16 flex-[100_0_auto] px-2 text-xs font-bold"
  }.freeze
  TAB_FILLER_CLASSES = "-mr-px min-w-0 flex-1 border-b border-line bg-page not-first:border-l".freeze
  CHANGE_TAB_CLASSES = %w[
    flex h-12 w-10 shrink-0 items-center justify-center border-b border-l border-line bg-page text-ink
    transition-colors hover:bg-surface-raised focus-visible:outline-2 focus-visible:-outline-offset-2
    focus-visible:outline-focus-ring
  ].join(" ").freeze
  # « Lancer » at the foot of a big card, in the ink of its school, framed by the stepped corners of the card joined by
  # a line (decisions of Anthony, 8 December: no icon, a button of the card's style); its lines in full ink on hover
  CAST_BUTTON_CLASSES = %w[
    group relative inline-flex items-center justify-center text-(--tone) text-[11px] font-bold tracking-[0.16em]
    uppercase enabled:hover:[--line-art:var(--tone)] disabled:cursor-default
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # Its lower corners on those of the card (inset :peek of 14 px, :big of 12 px, CORNER_CLASSES), as large
  CAST_BUTTON_SIZES = { true => "mt-1 -mx-1 h-8 [--corner:14px]", false => "mt-2 -mx-2.5 h-10 [--corner:18px]" }.freeze
  CAST_CORNER_CLASSES = ["top-0 left-0", "top-0 right-0 -scale-x-100", "bottom-0 left-0 -scale-y-100",
                         "bottom-0 right-0 -scale-100"].freeze
  # The lines that join the corners: where their stroke ends (13 and 1 of their box of 14), as thick
  CAST_EDGE_CLASSES = [
    "top-[calc(var(--corner)/28)] inset-x-[calc(var(--corner)*13/14)] h-[calc(var(--corner)/14)]",
    "bottom-[calc(var(--corner)/28)] inset-x-[calc(var(--corner)*13/14)] h-[calc(var(--corner)/14)]",
    "left-[calc(var(--corner)/28)] inset-y-[calc(var(--corner)*13/14)] w-[calc(var(--corner)/14)]",
    "right-[calc(var(--corner)/28)] inset-y-[calc(var(--corner)*13/14)] w-[calc(var(--corner)/14)]"
  ].freeze

  # A level on the big card that may pay its spell: a label of the tab of the band (its radio button), in gold once
  # chosen (data-chosen, spell_deck_controller.js#markChosen)
  SLOT_CHOICE_CLASSES = %w[
    flex h-5 cursor-pointer items-center gap-1 rounded-md border border-line px-1.5 text-[10px] font-bold text-ink
    tabular-nums transition-colors hover:bg-surface-raised data-chosen:border-chosen-line data-chosen:bg-primary-soft
    data-chosen:text-primary-soft-ink
  ].join(" ").freeze
  # A target of a spell that heals, its box hidden inside (sr-only): as small as a level of slot (20 px, decisions of
  # Anthony, 7 December: six players took three lines, the text of the spell had no room left), faded out of range
  TARGET_CHOICE_CLASSES = %w[
    relative flex h-5 cursor-pointer items-center rounded-md border border-line px-1.5 text-[10px] font-bold text-ink
    transition-colors hover:bg-surface-raised has-checked:border-chosen-line has-checked:bg-primary-soft
    has-checked:text-primary-soft-ink has-focus-visible:outline-2 has-focus-visible:outline-offset-2
    has-focus-visible:outline-focus-ring has-disabled:cursor-not-allowed has-disabled:opacity-50
    has-disabled:hover:bg-transparent
  ].join(" ").freeze
  # « Tous », before the targets (check_all_controller.js): pressed while they all are ticked
  WHOLE_GROUP_CLASSES = %w[
    flex h-5 items-center rounded-md border border-dashed border-line px-1.5 text-[10px] font-bold text-ink
    transition-colors not-scripted:hidden hover:bg-surface-raised aria-pressed:border-solid
    aria-pressed:border-chosen-line aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink
  ].join(" ").freeze
  SLOT_DIAMOND_CLASSES = {
    true => "size-[7px] shrink-0 rotate-45 rounded-[1px] bg-brass",
    false => "size-[7px] shrink-0 rotate-45 rounded-[1px] ring-1 ring-field-line ring-inset"
  }.freeze

  # The tabs of the band: the cantrips (no slot), then every level of slot (the pact slots beside the others), then a
  # level of spell with no slot at all, so that its cards may still be seen
  def spell_deck_tabs(character, piles)
    options = spell_slot_options(character)
    tabs = options + (piles.keys - options.map(&:level)).map { |level| SpellCastsHelper::SlotOption.new("", level, 0, 0, nil) }
    tabs.sort_by(&:level)
  end

  # The id of the radio button of a tab, that the levels on the big card name (label for=)
  def spell_deck_tab_id(tab)
    "#{SpellDecksHelper::FORM_ID}-slot-#{tab.value.presence&.parameterize || "level-#{tab.level}"}"
  end

  def spell_deck_slot_choice_label(option)
    level = t("game_rooms.spell_deck.level", level: option.level)
    option.pool ? "#{option.pool} · #{level}" : level
  end

  def spell_deck_tab_classes(tab)
    "#{LEVEL_TAB_CLASSES} #{TAB_WIDTH_CLASSES[tab.level.zero?]}"
  end

  def spell_deck_tab_label(tab)
    tab.level.zero? ? t("game_rooms.spell_deck.cantrips") : tab.level.to_s
  end

  # The slots that may pay the spell: its level or higher, one left at least (none for a cantrip)
  def spell_deck_slots(character, spell)
    level = spell["level"].to_i
    return [] if level.zero?

    spell_slot_options(character).select { |option| option.level >= level && option.left.positive? }
  end

  # The words of a tab of the band for a screen reader and its tooltip: « Sorts mineurs », « Niveau 1 : 3 sur 4 », its
  # pool before it if needed
  def spell_deck_slot_name(option)
    return t("game_rooms.spell_deck.cantrips_name") if option.level.zero?
    return t("game_rooms.spell_deck.level_name", level: option.level) if option.count < 1

    name = t("game_rooms.spell_deck.slot_option", level: option.level, left: option.left, count: option.count)
    option.pool ? "#{option.pool} · #{name}" : name
  end
end
