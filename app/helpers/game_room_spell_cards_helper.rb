# The panels of a player in the game room in the art direction of the cards (decision of 1 December): the spells of
# the panel « Sorts » as small cards (game_rooms/_spell_small_card), its slots as diamonds, the « Changer mes sorts »
# kept at the foot of its panel, the values of « Ma fiche » between − and + in a pill. The cards of the Spells step: CharacterSheets::SpellCardsHelper
module GameRoomSpellCardsHelper
  # The frame and the corners of a card in the tone of its school, smaller, in the ratio of a card of the step
  # (164 × 200, aspect-[41/50]); the whole card a button that opens its big card. Its foot (pb-5) keeps its casting
  # time and its tags clear of the corners
  SMALL_CARD_CLASSES = "group/face relative flex aspect-[41/50] w-full cursor-pointer flex-col items-center " \
                       "overflow-hidden rounded-[12px] border border-line bg-surface px-3 pt-3 pb-5 text-center " \
                       "text-ink [--line-art:color-mix(in_srgb,var(--tone)_55%,transparent)] " \
                       "motion-safe:transition motion-safe:duration-150 hover:-translate-y-0.5 " \
                       "hover:border-field-line focus-visible:outline-2 focus-visible:outline-offset-2 " \
                       "focus-visible:outline-focus-ring".freeze
  # The foot of a panel that keeps its « Changer mes … » in view: stuck to the bottom of the content that scrolls, on
  # the surface of the panel, a line above it
  PANEL_FOOT_CLASSES = "sticky -bottom-4 z-10 -mx-5 -mb-4 border-t border-line bg-surface px-5 py-3".freeze
  # A − or a + of a value of the sheet (game_rooms/vitals/_stepper_pill): a round on the background of the fields, the
  # surface on hover; ink on field 10 or more. Faded only when the server says it is unavailable (data-unavailable: a
  # resource spent), not by disabled: Turbo disables the button while its form is sent, and every click showed a
  # forbidden cursor (decision of 1 December). Unavailable, the plain arrow and no surface on hover: the forbidden
  # cursor read as a fault (Anthony, 6 December)
  STEPPER_PILL_BUTTON_CLASSES = "grid size-7 cursor-pointer place-items-center rounded-full text-ink " \
                                "transition-colors hover:bg-surface data-unavailable:cursor-default " \
                                "data-unavailable:hover:bg-transparent data-unavailable:opacity-40 " \
                                "focus-visible:outline-2 focus-visible:outline-focus-ring".freeze
  # A spell slot (game_rooms/_spell_slots): a diamond of the summary, in gold, filled while left, hollow once spent
  # (pressed), as the tabs of the deck (decision of Anthony, 6 December: one way for both); the button itself turned,
  # its focus ring turns with it
  SLOT_DIAMOND_CLASSES = "size-3.5 rotate-45 cursor-pointer rounded-[2px] border-2 border-brass bg-brass " \
                         "transition-colors aria-pressed:bg-transparent focus-visible:outline-2 " \
                         "focus-visible:outline-offset-2 focus-visible:outline-focus-ring".freeze

  # The deck of a player's character, read by the game master from the card of its turn
  def spells_read_on_turn_card?(fighter)
    fighter.side == :player && fighter.character.spells.present?
  end

  # « Changer mes sorts »: a character whose class has spells to choose, out of a turn by turn
  # (GameTables::SpellChoicesController checks the same)
  def own_spells_changeable?(character)
    return false if character.game_table.turns_running?

    character.complete? && character.spell_choices_by_class.any? { |choices| choices.groups.any? }
  end
end
