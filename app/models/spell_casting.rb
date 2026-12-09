# How a player casts a spell on their turn, from the window « Sorts » of the card of the turn
# (character_fields.spell_casting, decisions of Anthony, 4 December): the action of the turn it spends, read in its
# casting time (the field of the spell the template names, before its first comma: « Action bonus, juste après… » is
# « Action bonus »), whether it needs concentration (the field the template names), the casting times that may be
# spent on a turn. A spell whose casting time spends none (« 1 minute ») is not cast from the window, nor one whose
# casting time is spent out of its turn (out_of_turn: « Réaction », offered when a creature hits the character,
# ReactionOffers)
class SpellCasting
  # What a spell gives back to each target: its dice (those of a higher slot added), whether the spellcasting modifier
  # is added, how many targets at most
  Healing = Data.define(:count, :sides, :bonus, :adds_modifier, :targets)
  # The area a spell hits on the map, in the unit of the grid: size is the radius of a sphere, a cylinder or an
  # emanation, the length of a cone or a line, the side of a cube
  Area = Data.define(:geometry, :size, :width, :height)
  AREA_GEOMETRIES = %w[cone cube cylinder emanation line sphere].freeze

  def initialize(settings)
    @settings = settings.to_h
  end

  def offered? = @settings.present?

  # Its healing cast with a slot of slot_level (healing: the fields of the spells that say it, in dice or a number:
  # « 70 » for Heal, no die rolled), nil for a spell that heals nothing the server can work out
  def healing_of(spell, slot_level)
    fields = @settings["healing"].to_h
    properties = spell["properties"].to_h
    dice = healing_dice(properties[fields["dice_from"]]) if fields["dice_from"]
    return unless dice

    levels = [slot_level.to_i - spell["level"].to_i, 0].max
    higher = higher_slot_healing(properties[fields["per_slot_level_from"]], dice)
    Healing.new(count: dice.count + (higher.count * levels), sides: dice.sides,
                bonus: dice.bonus + (higher.bonus * levels),
                adds_modifier: properties[fields["adds_modifier_from"]] == true,
                targets: [properties[fields["targets_from"]].to_i, 1].max)
  end

  # How far it reaches in the unit of the grid (range_from), nil without a limit
  def range_of(spell)
    value = spell.dig("properties", @settings["range_from"]) if @settings["range_from"]
    BigDecimal(value.to_s) if value.is_a?(Numeric)
  end

  # Its area (area: the fields of the spells that say it), nil for a spell that aims at targets
  def area_of(spell)
    area = @settings["area"].to_h
    properties = spell["properties"].to_h
    geometry = area["shapes"].to_a.find { |shape| shape["shape"] == properties[area["shape_from"]] }&.dig("geometry")
    size = properties[area["size_from"]]
    return unless geometry && size.is_a?(Numeric)

    Area.new(geometry:, size: BigDecimal(size.to_s), width: area_number(properties[area["width_from"]]),
             height: area_number(properties[area["height_from"]]))
  end

  # « Action bonus », in the words of the spell
  def casting_time_of(spell)
    spell.dig("properties", @settings["casting_time_from"]).to_s.split(",").first.to_s.strip
  end

  # The action of the turn it spends on its turn; nil for one spent out of it
  def turn_action_of(spell)
    casting_time_entry(spell)&.then { |time| time["turn_action"] unless time["out_of_turn"] }
  end

  # The action of the turn it spends out of its turn (« Réaction »); nil for the others
  def out_of_turn_action_of(spell)
    casting_time_entry(spell)&.then { |time| time["turn_action"] if time["out_of_turn"] }
  end

  # What it answers when spent out of the turn (ReactionTriggers: « hit » for Shield), read in the list field of the
  # spells the template names (reaction_triggers); nil for a spell that answers nothing. A template copied before this
  # setting (a table already playing) keeps the first rule: every reaction answers a hit
  def reaction_trigger_of(spell)
    return ReactionTriggers::Hit::KEY unless @settings.key?("reaction_triggers")

    settings = @settings["reaction_triggers"].to_h
    option = spell.dig("properties", settings["trigger_from"])
    settings["triggers"].to_a.find { |trigger| trigger["option"] == option }&.dig("trigger")
  end

  def concentration?(spell) = spell.dig("properties", @settings["concentration_from"]) == true

  # The field of the sheet rolled to keep the concentration after a damage, nil when the template asks none
  def concentration_save_field = @settings.dig("concentration_save", "field")

  # Its difficulty: the damage divided, never under the minimum nor over the maximum (« DD 10 ou la moitié des dégâts
  # si plus haut, 30 au plus »)
  def concentration_save_difficulty(damage)
    save = @settings["concentration_save"]
    (damage / save["damage_divisor"]).clamp(save["minimum"], save["maximum"])
  end

  # Every action of the turn the window may spend: once all are used, its button greys
  def turn_actions = casting_times.reject { |time| time["out_of_turn"] }.pluck("turn_action").compact.uniq

  # Every action of the turn spent out of it (« Réaction »)
  def out_of_turn_actions = casting_times.select { |time| time["out_of_turn"] }.pluck("turn_action").compact.uniq

  private

  def area_number(value) = (BigDecimal(value.to_s) if value.is_a?(Numeric))

  # What each slot above the level of the spell adds: dice of the same die, or a number (« 10 » for Heal)
  def higher_slot_healing(text, dice)
    higher = healing_dice(text)
    higher&.sides == dice.sides ? higher : CreatureDamage::Dice.new(count: 0, sides: dice.sides, bonus: 0, kind: "")
  end

  # Dice (« 2d4 »), or a whole number of hit points without dice (« 70 »: no die, sides 0)
  def healing_dice(text)
    dice = CreatureDamage.parse(text)
    return dice if dice

    number = Integer(text.to_s.strip, 10, exception: false)
    CreatureDamage::Dice.new(count: 0, sides: 0, bonus: number, kind: "") if number&.positive?
  end

  def casting_times = @settings["casting_times"].to_a

  def casting_time_entry(spell)
    casting_time = casting_time_of(spell)
    casting_times.find { |time| time["casting_time"] == casting_time }
  end
end
