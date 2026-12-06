# The attacks of the weapons a player's character holds (decision of 26 November), in the form of the attacks of a
# creature ({ name, to_hit, damage }: FieldTypes::Attacks), so that the room shows them the same way. The template says
# how they are worked out (character_fields.weapon_attacks, checked by SheetTemplates::WeaponAttacksCheck): a melee
# weapon uses melee_ability (Strength), a ranged one ranged_ability (Dexterity), a finesse one the better of the two;
# the bonus to hit adds the proficiency bonus when the class (training_from) has the training the weapon needs, and the
# bonus of its fighting style to a ranged weapon (Archery); a kind of weapon it has the mastery of names its mastery
# property# (its category, or its kind: the shortswords of a rogue); the damage is its dice plus the same modifier. Both
# add the magic bonus of the weapon (+1, once attuned: Attunable). A versatile weapon gives a second line, with two
# hands, while no shield is equipped (decision: the player takes the line that fits how they hold it). The damage adds
# the bonus of its stance for the ability of the attack (the rage, CharacterStances#stance_damage_bonus), and a melee
# weapon held with two hands carries the lowest a die of its damage counts (damage_die_minimum, Great Weapon Fighting:
# the fighting style effect two_handed_damage_die_minimum), read by TurnAttacks::WeaponAttack
module CharacterSheets
  class WeaponAttacks
    # How far the weapon strikes, in the unit of the grid of the template (TurnAttacks::Reach): its reach in melee when
    # longer than a cell, its normal and long range when shot or thrown, and whether it is a ranged weapon
    REACH_PROPERTIES = %w[ranged reach range_normal range_long].freeze
    def initialize(character)
      @character = character
      @settings = character.game_table.weapon_attacks
    end

    def call
      return [] unless @settings

      items = @character.equipped_items
      holds_shield = items.any?(&:shield?)
      items.select(&:weapon?).flat_map { |weapon| lines_of(weapon, holds_shield) }
    end

    private

    def lines_of(weapon, holds_shield)
      properties = weapon.properties
      ability, modifier = ability_for(properties)
      modifier += weapon.magic_bonus
      attack = { to_hit: modifier + proficiency_for(properties) + style_bonus(properties), properties:,
                 damage_bonus: modifier + @character.stance_damage_bonus(ability) }
      lines = [attack_line(weapon.name, properties["damage_dice"], attack, two_hands: properties["two_handed"])]
      two_handed_dice = properties["versatile_dice"]
      return lines if two_handed_dice.blank? || holds_shield

      lines << attack_line(two_handed_name(weapon.name), two_handed_dice, attack, two_hands: true)
    end

    # Its type of damage as a key the server reads (DamageDefenses), and by its name in the damage the page shows
    def attack_line(name, dice, attack, two_hands:)
      properties = attack[:properties]
      damage_type = properties["damage_type"].presence
      bonus = attack[:damage_bonus]
      damage = ["#{dice}#{signed(bonus) unless bonus.zero?}", damage_type_name(damage_type)].compact_blank.join(" ")
      { "name" => name, "to_hit" => attack[:to_hit], "damage" => damage, "damage_type" => damage_type,
        "mastery" => mastery_of(properties), "damage_die_minimum" => (die_minimum(properties) if two_hands) }
        .merge(properties.slice(*REACH_PROPERTIES)).compact
    end

    # Great Weapon Fighting: the dice of a melee weapon held with two hands never count under this
    def die_minimum(properties)
      @character.fighting_style_effects["two_handed_damage_die_minimum"] unless properties["ranged"]
    end

    # The name the field of the items gives a type (« perforant » for "piercing"), the type as written for an item
    # whose field is a text (a table made before the types)
    def damage_type_name(damage_type)
      return unless damage_type

      field = damage_type_field
      field ? FieldTypes.of(field).summary_text(damage_type, field) : damage_type
    end

    def damage_type_field
      @damage_type_field ||= @character.game_table.current_template_fields("item_fields")
                                       .find { |field| field["key"] == "damage_type" }
    end

    # The bonus of the fighting style to a ranged weapon (Archery)
    def style_bonus(properties)
      properties["ranged"] ? @character.fighting_style_effects["ranged_attack_bonus"].to_i : 0
    end

    # The mastery property of a kind of weapon the character has the mastery of
    def mastery_of(properties)
      kind = properties["weapon_kind"]
      return unless kind && @character.weapon_masteries.to_a.include?(kind)

      @character.weapon_mastery_choices.offered_kinds.find { |offered| offered.key == kind }&.mastery
    end

    def two_handed_name(name)
      label = @settings["two_handed_label"]
      label.present? ? "#{name}, #{label}" : name
    end

    # The ability of the attack and its modifier: the melee one, the ranged one, the better of the two for a finesse
    # weapon (the melee one when even: a raging barbarian keeps their bonus)
    def ability_for(properties)
      melee_key, ranged_key = @settings.values_at("melee_ability", "ranged_ability")
      melee, ranged = modifiers.values_at(melee_key, ranged_key).map(&:to_i)
      return (ranged > melee ? [ranged_key, ranged] : [melee_key, melee]) if properties["finesse"]

      properties["ranged"] ? [ranged_key, ranged] : [melee_key, melee]
    end

    def proficiency_for(properties)
      return 0 unless trained_with?(properties)

      computed[:values][@settings["proficiency"]].to_i
    end

    # The class names the category of the weapon (martial-weapons) or its kind (shortswords: the rogue, the monk); a
    # class it multiclassed into adds the training it gives (ChoiceEffects::Multiclass)
    def trained_with?(properties)
      return false if @settings["training_from"].blank?

      reader = SheetReader.new(fields: @character.sheet_fields, sheet: @character.sheet, level_thresholds: [],
                               modifiers: {})
      training = Array(reader.class_effects(@settings["training_from"])["training"])
      training |= @character.class_levels.training if @character.class_levels.multiclassed?
      properties.values_at("training", "weapon_kind").compact.intersect?(training)
    end

    def modifiers
      computed[:modifiers]
    end

    def computed
      @computed ||= @character.computed_sheet_values
    end

    def signed(number)
      number.negative? ? number.to_s : "+#{number}"
    end
  end
end
