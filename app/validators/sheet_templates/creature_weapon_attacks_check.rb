module SheetTemplates
  # How the attack of a weapon given to a creature is worked out (character_fields.creature_weapon_attacks, decision of
  # Anthony, 5 December: « Table dans le modèle »; CharacterSheets::CreatureWeaponAttack), when the template declares
  # it: the abilities of a melee and of a ranged attack, each an ability of the sheet of the NPCs; the list of that
  # sheet that gives the proficiency bonus (proficiency_from: the challenge rating), and the bonus of each of its
  # options (proficiency_by_rating, from 0 to 20)
  class CreatureWeaponAttacksCheck < Check
    ABILITY_PARAMETERS = %w[melee_ability ranged_ability].freeze
    PARAMETERS = (ABILITY_PARAMETERS + %w[proficiency_from proficiency_by_rating]).freeze
    PROFICIENCY_BONUSES = (0..20)

    def call
      attacks = @sheet_template.character_fields.to_h["creature_weapon_attacks"]
      return [] if attacks.nil?
      return [[:invalid_creature_weapon_attacks, {}]] unless attacks.is_a?(Hash)

      parameter_errors(attacks) + ability_errors(attacks) + proficiency_errors(attacks)
    end

    private

    def parameter_errors(attacks)
      (attacks.keys - PARAMETERS).map { |parameter| [:unknown_creature_weapon_attacks_parameter, { parameter: }] }
    end

    def ability_errors(attacks)
      ABILITY_PARAMETERS.reject { |parameter| npc_field(attacks[parameter])&.dig("type") == "ability" }
                        .map { |parameter| [:invalid_creature_weapon_attacks_ability, { parameter: }] }
    end

    # A list of the sheet of the NPCs, each value of the bonuses one of its options
    def proficiency_errors(attacks)
      field = npc_field(attacks["proficiency_from"])
      return [[:invalid_creature_weapon_attacks_rating, {}]] unless field && field["type"] == "choice"
      return [] if valid_bonuses?(attacks["proficiency_by_rating"], Array(field["options"]))

      [[:invalid_creature_weapon_attacks_proficiency, { count: PROFICIENCY_BONUSES.max }]]
    end

    def valid_bonuses?(bonuses, options)
      bonuses.is_a?(Hash) && (bonuses.keys - options).empty? &&
        bonuses.values.all? { |bonus| bonus.is_a?(Integer) && PROFICIENCY_BONUSES.cover?(bonus) }
    end

    def npc_field(key)
      fields_of("npc_fields").find { |field| field["key"] == key }
    end
  end
end
