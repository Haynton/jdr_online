# The big card of a spell read before it is chosen (mockup turn-bottom.html, « big-card »): above a card of the hand
# under the pointer, and beside the list of « Grimoire » (spell_peek_controller.js)
module SpellPeeksHelper
  # 232 px in the tarot ratio of the cards of the site (7/12); placed by the classes of its place, fixed or absolute
  CARD_CLASSES = %w[
    flex aspect-[7/12] w-58 flex-col items-center overflow-hidden rounded-[18px] border border-line bg-surface
    px-4.5 pt-5.5 pb-5 text-center text-ink shadow-[0_14px_30px_rgb(39_33_26/0.16)]
    dark:shadow-[0_14px_30px_rgb(0_0_0/0.5)]
  ].join(" ").freeze
  # Above the card of the hand, growing from its foot; never on a phone (no pointer to rest)
  HAND_PEEK_CLASSES = "pointer-events-none fixed z-50 hidden origin-bottom motion-safe:animate-spell-peek " \
                      "md:data-shown:flex".freeze
  # Beside « Grimoire », 16 px from it and on its top: placed from the inside of its 1 px border
  GRIMOIRE_PEEK_CLASSES = "absolute -top-px left-[calc(100%+1rem+1px)] hidden md:flex".freeze

  # What it does, as far as the catalogue says it: « Soigner · Concentration »
  def spell_peek_facts(game_table, entry)
    (spell_intents(entry, spell_browse_field(game_table)) + spell_tags(entry)).join(" · ")
  end

  # Shown when « Grimoire » opens: the first spell at hand, else the first one it lists
  def spell_peek_first(spells, hand)
    spell_hand_spells(spells, hand).first || spells.first
  end
end
