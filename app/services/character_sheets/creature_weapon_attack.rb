# The line of attack of a weapon of the game given to an NPC or an enemy (decision of Anthony, 5 December: « ajouté
# depuis les armes du jeu »), in the form of its other attacks (FieldTypes::Attacks), worked out as the template says
# (character_fields.creature_weapon_attacks, checked by SheetTemplates::CreatureWeaponAttacksCheck): the modifier of
# melee_ability, of ranged_ability for a ranged weapon, the better of the two for a finesse one, as for a player's
# weapon (CharacterSheets::WeaponAttacks); the bonus to hit adds the proficiency bonus of its rating (a creature is
# trained with the weapons it carries); the damage is the dice of the weapon plus the same modifier. Its reach or its
# range in numbers (a melee weapon without reach strikes the next cell) and as a text, in the language of the table
module CharacterSheets
  class CreatureWeaponAttack
    def initialize(creature)
      @creature = creature
      @game_table = creature.game_table
      @settings = @game_table.creature_weapon_attacks.to_h
    end

    def call(weapon)
      properties = weapon.properties
      modifier = modifier_for(properties)
      @game_table.in_its_language do
        { "name" => weapon.name, "to_hit" => modifier + proficiency_bonus, "damage" => damage(properties, modifier),
          "damage_type" => properties["damage_type"].presence }.merge(distances(properties)).compact
      end
    end

    private

    def modifier_for(properties)
      melee, ranged = modifiers.values_at(@settings["melee_ability"], @settings["ranged_ability"]).map(&:to_i)
      return [melee, ranged].max if properties["finesse"]

      properties["ranged"] ? ranged : melee
    end

    def proficiency_bonus
      rating = @creature.sheet.to_h[@settings["proficiency_from"]]
      @settings["proficiency_by_rating"].to_h[rating.to_s].to_i
    end

    def damage(properties, modifier)
      dice = "#{properties['damage_dice']}#{signed(modifier) unless modifier.zero?}"
      [dice, damage_type_name(properties["damage_type"])].compact_blank.join(" ")
    end

    # The name the field of the items gives its type (« tranchant » for "slashing")
    def damage_type_name(damage_type)
      field = @game_table.current_template_fields("item_fields").find { |candidate| candidate["key"] == "damage_type" }
      return damage_type unless damage_type && field

      FieldTypes.of(field).summary_text(damage_type, field)
    end

    def distances(properties)
      return ranged_distances(properties) if properties["ranged"]

      reach = properties["reach"] || @game_table.grid["cell_length"]
      { "reach" => reach, "range" => I18n.t("character_sheets.creature_weapon_attack.reach", distance: length(reach)) }
    end

    def ranged_distances(properties)
      normal, long = properties.values_at("range_normal", "range_long")
      { "range_normal" => normal, "range_long" => long,
        "range" => I18n.t("character_sheets.creature_weapon_attack.range", normal: number(normal),
                                                                           long: length(long)) }
    end

    # « 1,5 m » in the unit of the grid of the template
    def length(distance)
      [number(distance), @game_table.grid["unit"]].compact_blank.join(" ")
    end

    def number(distance)
      ActiveSupport::NumberHelper.number_to_rounded(distance, precision: 2, strip_insignificant_zeros: true)
    end

    def modifiers
      @modifiers ||= @creature.computed_sheet_values[:modifiers]
    end

    def signed(number)
      number.negative? ? number.to_s : "+#{number}"
    end
  end
end
