module TurnSpells
  # The hit points a spell that heals gives back (SpellCasting#healing_of: Healing Word, 2d4 and the modifier of the
  # spellcasting ability of the class it was chosen for), rolled by the server for each target: characters of the table
  # that have hit points and are not dead, as many as the spell heals at most. Without a target, nothing is healed (the
  # game master applies it). Raises Cast::Refused for more targets than the spell heals. Call it with the targets locked
  class Healing
    def initialize(caster, spell, slot_level, targets, random:)
      @caster = caster
      @spell = spell
      @targets = targets.select(&:hit_points).reject(&:dead?)
      @healing = caster.game_table.spell_casting.healing_of(spell, slot_level)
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
      result = DiceRolls::Roller.new(count: @healing.count, sides: @healing.sides, bonus: @healing.bonus + modifier,
                                     random: @random).call
      before = target.hit_points["current"]
      target.change_hit_points(result.total)
      target.save!
      { "character_id" => target.id, "target" => target.name, "notation" => result.notation,
        "hit_points_healed" => target.hit_points["current"] - before }
    end

    def modifier
      return 0 unless @healing.adds_modifier

      ability = CharacterSheets::SpellChoices.new(@caster, class_option: @spell[CharacterSheets::SpellChoices::CLASS_MARK])
                                             .ability
      @caster.computed_sheet_values[:modifiers][ability].to_i
    end
  end
end
