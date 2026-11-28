# The big die that rolls in the middle of the game room when someone rolls from the panel « Dés »
# (game_rooms/_dice_roll_animation, dice_roll_animation_controller.js), seen by who rolled only (decision of
# 28 November): it tumbles, stops on the face the server rolled, flashes on a natural 20 or 1 of a d20, shows its
# total, then fades away. Decoration only: the panel and the chat already say the result to screen readers
module GameRoomDiceAnimationHelper
  STAGE_ID = "dice-roll-stage".freeze
  MOST_DICE_SHOWN = 6
  CRITICAL_SIDES = 20

  DIE_SIZE_CLASSES = { 1 => "size-28", 2 => "size-24" }.freeze
  SMALL_DIE_SIZE_CLASS = "size-16".freeze
  # The die kept dims once the roll stops: with advantage, the die thrown away
  THROWN_AWAY_DIE_CLASSES = "transition-opacity duration-300 group-data-settled/roll:opacity-35".freeze
  # A natural 20 fills the die in gold, a natural 1 draws it in red, once it stops; no glow (Anthony's request)
  CRITICAL_DIE_CLASSES = {
    success: "group-data-settled/roll:fill-primary-soft",
    failure: "group-data-settled/roll:stroke-error-ink"
  }.freeze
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

  def roll_card_critical_classes(critical)
    CRITICAL_CARD_CLASSES[critical]
  end

  # Each die shown, with whether it counts; the first ones only, when many dice are rolled
  def rolled_dice_shown(line)
    still_to_find = Array(line.event_params["kept"]).dup
    Array(line.event_params["dice"]).first(MOST_DICE_SHOWN).map do |value|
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

  def rolled_die_size_class(line)
    DIE_SIZE_CLASSES.fetch(rolled_dice_shown(line).size, SMALL_DIE_SIZE_CLASS)
  end

  # A single die without a bonus is its own total: nothing to add up
  def roll_has_sum?(line)
    Array(line.event_params["kept"]).size > 1 || !line.event_params["bonus"].to_i.zero?
  end

  # « 14 + 5 », what makes the total: the dice kept (their sum past a few), then the bonus
  def roll_sum_expression(line)
    kept = Array(line.event_params["kept"])
    dice_part = kept.size <= MOST_DICE_SHOWN ? kept.join(" + ") : kept.sum.to_s
    bonus = line.event_params["bonus"].to_i
    return dice_part if bonus.zero?

    "#{dice_part} #{bonus.negative? ? '−' : '+'} #{bonus.abs}"
  end

  # :success on a natural 20 of a single d20, :failure on a natural 1, nil otherwise
  def roll_critical(line)
    kept = Array(line.event_params["kept"])
    return unless line.event_params["sides"] == CRITICAL_SIDES && kept.size == 1

    { CRITICAL_SIDES => :success, 1 => :failure }[kept.first]
  end

  def roll_animation_data(line)
    { controller: "dice-roll-animation", dice_roll_animation_sides_value: line.event_params["sides"],
      dice_roll_animation_critical_value: roll_critical(line).to_s }
  end
end
