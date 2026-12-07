module TurnSpells
  # The hit points a spell that heals gives back (SpellCasting#healing_of: Healing Word, 2d4 and the modifier of the
  # spellcasting ability of the class it was chosen for), rolled by the server for each target: characters of the table
  # that have hit points and are not dead, as many as the spell heals at most, with what the options of the caster add
  # (SpellChoices#healing_bonus: Disciple of Life). Without a target, nothing is healed (the
  # game master applies it). Raises Cast::Refused for more targets than the spell heals. Call it with the targets locked
  class Healing
    Fixed = Data.define(:total, :notation)

    def initialize(caster, spell, slot_level, targets, random:)
      @caster = caster
      @spell = spell
      @targets = targets.select(&:hit_points).reject(&:dead?)
      @healing = caster.game_table.spell_casting.healing_of(spell, slot_level)
      @slot_level = slot_level
      @random = random
    end

    # What each target got back, kept on the line of the cast to take it back ({ character_id, target, notation,
    # hit_points_healed }); none for a spell that heals nothing
    def call
      return [] unless @healing && @targets.any?
      raise Cast::Refused if @targets.size > @healing.targets

      @targets.map { |target| heal(target) }
    end

    private

    def heal(target)
      result = roll(modifier + options_bonus)
      before = target.hit_points["current"]
      target.change_hit_points(result.total)
      target.save!
      { "character_id" => target.id, "target" => target.name, "notation" => result.notation,
        "hit_points_healed" => target.hit_points["current"] - before }
    end

    # Without dice (Heal), its number and what is added: « 70+8 »
    def roll(added)
      bonus = @healing.bonus + added
      return Fixed.new(bonus, [@healing.bonus, added].reject(&:zero?).join("+")) if @healing.sides.zero?

      DiceRolls::Roller.new(count: @healing.count, sides: @healing.sides, bonus:, random: @random).call
    end

    def modifier
      return 0 unless @healing.adds_modifier

      @caster.computed_sheet_values[:modifiers][spell_choices.ability].to_i
    end

    # What the options of the caster add with a slot (Disciple of Life: 2 and the level of the slot)
    def options_bonus
      effect = ChoiceEffects.find(ChoiceEffects::SpellHealingBonus::KEY)
      spell_choices.picked_options_with(effect.key).sum { |_option, value| effect.bonus(value, @slot_level) }
    end

    # The spells of the class the spell was chosen for: its ability, the options that add to its healing
    def spell_choices
      class_option = @spell[CharacterSheets::SpellChoices::CLASS_MARK]
      @spell_choices ||= CharacterSheets::SpellChoices.new(@caster, class_option:)
    end
  end
end
