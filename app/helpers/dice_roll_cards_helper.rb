# The card of a roll (shared/_dice_roll_card, dice_roll_animation_controller.js): its dice fall and spin, stop on
# faces given by the server, a natural 20 or 1 of a d20 colours them, then the total shows. In the middle of the game
# room when someone rolls from the panel « Dés », seen by who rolled only (decision of 28 November), then it fades
# away; on the error pages, a d20 that always rolls a 1 (errors/show). Decoration only: the panel, the chat or the
# page say the result in words. roll: what a roll keeps for it (DiceRolls::Animation.params, string keys)
module DiceRollCardsHelper
  STAGE_ID = "dice-roll-stage".freeze
  MOST_DICE_SHOWN = 6
  CRITICAL_SIDES = 20

  # Its shadow in the dark theme only (decision of 28 November: in the light theme, the shadow weighed on the card);
  # framed like the roll a player is asked (decision of Anthony, 5 December: « la bordure avec les éléments en escalier
  # de la DA »): a gold line inside its edge and the stepped corners (shared/_dice_roll_card)
  CARD_CLASSES = "relative rounded-[18px] border border-line bg-surface dark:shadow-lg " \
                 "[--line-art:color-mix(in_srgb,var(--color-brass)_55%,transparent)]".freeze
  # A roll in the flow of a window (shared/_dice_roll_card, bare: true): no frame, a little room around its die
  BARE_CARD_CLASSES = "py-2".freeze
  DIE_SIZE_CLASSES = { 1 => "size-28", 2 => "size-24" }.freeze
  SMALL_DIE_SIZE_CLASS = "size-16".freeze
  # A roll among several in one window (shared/_dice_roll_card, small: true)
  SMALL_CARD_DIE_CLASS = "size-10".freeze
  # The die kept dims once the roll stops: with advantage, the die thrown away
  THROWN_AWAY_DIE_CLASSES = "transition-opacity duration-300 group-data-settled/roll:opacity-35".freeze
  # A natural 20 fills the die in gold, a natural 1 draws it in red, once it stops; no glow (Anthony's request)
  CRITICAL_FILL_CLASSES = { success: "group-data-settled/roll:fill-primary-soft" }.freeze
  CRITICAL_STROKE_CLASSES = { failure: "group-data-settled/roll:stroke-error-ink" }.freeze
  # How each die falls (decision of 28 November: dice that all moved alike looked mechanical): a little later or
  # sooner, turning one way or the other, bouncing higher or lower, tipping forward or back; the first one always
  # the same, the others in turn (application.css, animations dice-drop, dice-tilt and dice-spin)
  DIE_MOTIONS = [
    { delay: 0, spin: -540, bounce: 22, tilt: 1 },
    { delay: 90, spin: 450, bounce: 16, tilt: -1 },
    { delay: 40, spin: -630, bounce: 26, tilt: -1 },
    { delay: 130, spin: 500, bounce: 18, tilt: 1 },
    { delay: 70, spin: -480, bounce: 20, tilt: 1 },
    { delay: 150, spin: 590, bounce: 14, tilt: -1 }
  ].freeze
  # How long the dice take to stop, before the latest one starts (the same in dice_roll_animation_controller.js)
  ROLL_DURATION = 1100
  # A real die thrown on a table, recorded by Anthony (dice_sound.js)
  SOUND = "die_thrown_on_table.m4a"
  # The border of the card follows
  CRITICAL_CARD_CLASSES = {
    success: "data-settled:border-brass",
    failure: "data-settled:border-error-ink"
  }.freeze
  CRITICAL_LABEL_CLASSES = { success: "text-brass", failure: "text-error-ink" }.freeze
  CRITICAL_LABEL_KEYS = {
    success: "game_rooms.panels.dice.critical_success", failure: "game_rooms.panels.dice.critical_failure"
  }.freeze

  def dice_roll_stage
    tag.div(id: STAGE_ID, aria: { hidden: true },
            class: "pointer-events-none fixed inset-0 z-50 flex items-center justify-center p-4")
  end

  # One ability rolled for a new character (CharacterSheets::AbilityScoreRoller, kept on it as ability_rolls), as a
  # card of a roll reads it: its dice, the best ones kept, their sum
  def ability_roll_params(result, sides)
    { "dice" => result["dice"], "kept" => result["kept"], "total" => result["total"], "sides" => sides, "bonus" => 0 }
  end

  def roll_card_critical_classes(critical)
    CRITICAL_CARD_CLASSES[critical]
  end

  # Each die shown, with whether it counts; the first ones only, when many dice are rolled
  def rolled_dice_shown(roll)
    still_to_find = Array(roll["kept"]).dup
    Array(roll["dice"]).first(MOST_DICE_SHOWN).map do |value|
      { value: value, kept: kept_die_taken?(still_to_find, value) }
    end
  end

  # Whether a die counts, taking it out of the dice still to find: two dice of the same value count once each
  def kept_die_taken?(still_to_find, value)
    index = still_to_find.index(value)
    return false if index.nil?

    still_to_find.delete_at(index)
    true
  end

  def rolled_die_size_class(roll)
    DIE_SIZE_CLASSES.fetch(rolled_dice_shown(roll).size, SMALL_DIE_SIZE_CLASS)
  end

  # A single die without a bonus is its own total: nothing to add up
  def roll_has_sum?(roll)
    Array(roll["kept"]).size > 1 || !roll["bonus"].to_i.zero?
  end

  # « 14 + 5 », what makes the total: the dice kept (their sum past a few), then the bonus
  def roll_sum_expression(roll)
    kept = Array(roll["kept"])
    dice_part = kept.size <= MOST_DICE_SHOWN ? kept.join(" + ") : kept.sum.to_s
    bonus = roll["bonus"].to_i
    return dice_part if bonus.zero?

    "#{dice_part} #{bonus.negative? ? '−' : '+'} #{bonus.abs}"
  end

  # :success on a natural 20 of a single d20, :failure on a natural 1, nil otherwise
  def roll_critical(roll)
    kept = Array(roll["kept"])
    return unless roll["sides"] == CRITICAL_SIDES && kept.size == 1

    { CRITICAL_SIDES => :success, 1 => :failure }[kept.first]
  end

  # stays: the card stays on the page once the dice stop, instead of fading away; sound: the dice sound as they land
  def roll_animation_data(roll, stays:, sound:)
    { controller: "dice-roll-animation", dice_roll_animation_sides_value: roll["sides"],
      dice_roll_animation_stays_value: stays, dice_roll_animation_sound_url_value: (asset_path(SOUND) if sound),
      dice_roll_animation_settle_after_value: roll_settle_after(roll) }
  end

  # The die at this place in the card falls in its own way, through CSS variables the keyframes read, and starts
  # later (die_delay_style)
  def die_motion_style(index)
    motion = DIE_MOTIONS[index % DIE_MOTIONS.size]
    "--die-spin-from: #{motion[:spin]}deg; --die-bounce: #{motion[:bounce]}; --die-tilt: #{motion[:tilt]}; " \
      "#{die_delay_style(index)}"
  end

  # On each of the three boxes of a die: a delay inside the shared animation (@theme) would be worked out once for
  # the whole page, not for each die
  def die_delay_style(index)
    "animation-delay: #{die_delay(index)}ms"
  end

  # How much later the die at this place starts, in milliseconds (and knocks: dice_roll_animation_controller.js)
  def die_delay(index)
    DIE_MOTIONS[index % DIE_MOTIONS.size][:delay]
  end

  def die_fill_classes(critical, kept)
    CRITICAL_FILL_CLASSES[critical] if kept
  end

  def die_stroke_classes(critical, kept)
    CRITICAL_STROKE_CLASSES[critical] if kept
  end

  private

  # The dice stop once the latest one has rolled
  def roll_settle_after(roll)
    ROLL_DURATION + rolled_dice_shown(roll).each_index.map { |index| die_delay(index) }.max
  end
end
