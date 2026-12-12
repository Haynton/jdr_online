# The hand of spells of a player above their turn card, then « Grimoire », every spell they may cast (mockup
# turn-bottom.html, version « Essai »; SpellHand keeps which ones are at hand)
module SpellHandsHelper
  HAND_ID = "game-room-spell-hand".freeze
  # Lifted by the border of the card, against which the region is placed: the hand 16 px above it, as in the mockup
  REGION_CLASSES = "mb-px".freeze
  GRIMOIRE_ID = "game-room-spell-grimoire".freeze
  GRIMOIRE_LIST_ID = "game-room-spell-grimoire-list".freeze
  # A straight row 16 px above the card, 10 px between two cards, wider than the card when it is full; on a phone, a
  # row that scrolls, « Grimoire » first, within reach of the thumb
  HAND_CLASSES = %w[
    pointer-events-auto flex items-end justify-center gap-2.5 pt-3 pb-4 max-md:w-full max-md:justify-start
    max-md:overflow-x-auto max-md:px-2 max-md:pt-6.5 max-md:[scrollbar-width:none]
  ].join(" ").freeze
  # The pile is the back of a card: every prepared spell waits there, whatever the magic (book, blood, song)
  GRIMOIRE_CARD_CLASSES = %w[
    justify-center gap-1 [--tone:var(--color-brass)]
    [--stripe:color-mix(in_srgb,var(--color-brass)_9%,var(--color-surface))]
    bg-[repeating-linear-gradient(45deg,var(--stripe)_0_5px,var(--color-surface)_5px_10px)]
  ].join(" ").freeze
  # The window of « Grimoire », in the middle of the screen with the big card of a spell beside it (256 px and 16 px
  # between, half of it to the left) and as high as it; the whole screen less 8 px on a phone
  GRIMOIRE_WINDOW_CLASSES = %w[
    fixed top-1/2 left-1/2 z-50 flex w-85 -translate-1/2 flex-col rounded-[18px] border border-line bg-surface
    text-ink shadow-2xl max-md:inset-2 max-md:w-auto max-md:translate-0 md:h-[min(24rem,calc(100dvh-2rem))]
    md:-translate-x-[calc(50%+8.5rem)]
  ].join(" ").freeze
  # Its head, held by the hand to move it, like the small windows of the turn (TurnWindowsHelper::HEAD_CLASSES)
  GRIMOIRE_HEAD_CLASSES = %w[
    flex flex-wrap touch-none items-center gap-x-3 gap-y-1.5 border-b border-line py-2.5 pr-2.5 pl-4
    md:cursor-grab md:active:cursor-grabbing
  ].join(" ").freeze
  # The big card of a spell of the hand, the size of a playing card (2/3, decision of Anthony, 8 December), placed by
  # spell_deck_controller.js#place; in the middle of the screen on a phone
  BIG_CARD_CLASSES = %w[
    fixed z-50 flex aspect-[2/3] flex-col overflow-hidden rounded-[18px] border border-line bg-surface text-ink
    shadow-2xl outline-none [--line-art:color-mix(in_srgb,var(--tone)_55%,transparent)] md:w-64
    max-md:top-1/2 max-md:left-1/2 max-md:max-h-[calc(100dvh-2rem)] max-md:w-[min(20rem,calc(100vw-1.5rem))]
    max-md:-translate-1/2 md:origin-bottom md:motion-safe:animate-spell-peek
  ].join(" ").freeze
  GRIMOIRE_LEVEL_CLASSES = %w[
    sticky top-0 z-1 flex items-center gap-2 bg-surface pt-3 pb-1 text-[9.5px] leading-[normal] font-bold
    tracking-[0.12em] text-brass uppercase after:order-1 after:h-px after:flex-1 after:bg-brass/40
  ].join(" ").freeze
  GRIMOIRE_PICK_CLASSES = %w[
    flex min-w-0 flex-1 cursor-pointer items-center gap-2.5 rounded-lg px-2 py-1.75 text-left text-ink
    hover:bg-surface-raised data-shown:bg-surface-raised before:size-2 before:shrink-0 before:rotate-45
    before:bg-(--tone)
    data-refused:*:opacity-50 data-refused:before:opacity-50
  ].join(" ").freeze
  PIN_CLASSES = {
    true => "border-chosen-line bg-primary-soft text-primary-soft-ink",
    false => "border-line bg-surface text-ink hover:bg-surface-raised disabled:cursor-default disabled:opacity-35"
  }.freeze
  METER_DIAMOND_CLASSES = {
    true => "size-2 rotate-45 bg-brass",
    false => "size-2 rotate-45 ring-[1.5px] ring-field-line ring-inset"
  }.freeze

  def spell_hand(character, spells = spell_deck_spells(character))
    SpellHand.new(character, spells.pluck("key"))
  end

  # The spells at hand, in the order they were put there
  def spell_hand_spells(spells, hand)
    by_key = spells.index_by { |spell| spell["key"] }
    hand.keys.filter_map { |key| by_key[key] }
  end

  # The frame of the big cards and of « Grimoire » stays while the turn lasts: one id a turn
  def spell_hand_deck_id(character, token)
    "#{HAND_ID}-deck-#{token.id}-#{character.game_table.turn_by_turn&.round}"
  end

  def spell_hand_pin_classes(held)
    "flex size-8 flex-none items-center justify-center rounded-full border #{PIN_CLASSES.fetch(held)}"
  end

  # What a row of « Grimoire » says under the name: why it cannot be cast now, else what it costs and its range
  def spell_grimoire_detail(character, spell, token)
    refusal = spell_deck_refusal(character, spell, token)
    return refusal if refusal

    [spell_deck_cost(character, spell, token), summary_spell_entry(spell).properties["range"]].compact_blank.join(" · ")
  end

  def spell_grimoire_level_name(level)
    level.zero? ? t("game_rooms.spell_deck.cantrips") : t("game_rooms.spell_deck.level_name", level: level)
  end
end
