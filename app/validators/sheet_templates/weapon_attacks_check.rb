module SheetTemplates
  # The weapon attacks of the template (character_fields.weapon_attacks, CharacterSheets::WeaponAttacks), when it
  # declares them: only the settings it knows, the abilities of a melee and of a ranged attack, each a field of the
  # character sheet of the type it names (an ability, the computed proficiency bonus, the list whose option gives the
  # training of the class), and the words of a two-handed attack on one line. In the game room (TurnAttacks, decision of
  # 4 December): the action of a turn an attack spends (turn_action, one of character_fields.turn_actions) and the one
  # an attack of opportunity spends out of the turn (opportunity_turn_action: « Réaction », decision of Anthony,
  # 5 December; without it, no attack of opportunity), the mode
  # of the dice at long range (long_range_mode, one of dice_rolls.modes) and the faces of the d20 that always hit
  # (critical_hit, the dice of the damage rolled twice) or always miss (critical_miss). The strike of a character
  # without a weapon (unarmed_strike: its name, its damage before the melee modifier, its type of damage)
  class WeaponAttacksCheck < Check
    # The settings that name a field of the character sheet, with the type of that field
    REFERENCES = {
      "melee_ability" => "ability", "ranged_ability" => "ability", "proficiency" => "computed",
      "training_from" => "choice"
    }.freeze
    ROOM_PARAMETERS = %w[turn_action opportunity_turn_action long_range_mode critical_hit critical_miss].freeze
    PARAMETERS = (REFERENCES.keys + %w[two_handed_label unarmed_strike] + ROOM_PARAMETERS).freeze
    UNARMED_STRIKE_PARAMETERS = %w[name damage damage_type].freeze
    CRITICAL_FACES = (1..20)
    REQUIRED_PARAMETERS = %w[melee_ability ranged_ability].freeze

    def call
      attacks = character_fields_settings["weapon_attacks"]
      return [] if attacks.nil?
      return [[:invalid_weapon_attacks, {}]] unless attacks.is_a?(Hash)

      parameter_errors(attacks) + reference_errors(attacks) + label_errors(attacks["two_handed_label"]) +
        room_errors(attacks) + unarmed_strike_errors(attacks["unarmed_strike"])
    end

    private

    def character_fields_settings
      @sheet_template.character_fields.to_h
    end

    def parameter_errors(attacks)
      unknown = (attacks.keys - PARAMETERS).map { |parameter| [:unknown_weapon_attacks_parameter, { parameter: }] }
      missing = REQUIRED_PARAMETERS.reject { |parameter| attacks[parameter].present? }
                                   .map { |parameter| [:missing_weapon_attacks_parameter, { parameter: }] }
      unknown + missing
    end

    def reference_errors(attacks)
      REFERENCES.filter_map do |parameter, type|
        key = attacks[parameter]
        next if key.nil? || keys_of_type(character_fields, type).include?(key)

        [:invalid_weapon_attacks_field, { parameter:, type: type_name(type) }]
      end
    end

    def room_errors(attacks)
      errors = []
      %w[turn_action opportunity_turn_action].each do |parameter|
        next if declared?(attacks[parameter], "turn_actions")

        errors << [:invalid_weapon_attacks_turn_action, { parameter: }]
      end
      errors << [:invalid_weapon_attacks_mode, {}] unless declared?(attacks["long_range_mode"], "dice_rolls", "modes")
      errors + %w[critical_hit critical_miss].filter_map do |parameter|
        face = attacks[parameter]
        [:invalid_weapon_attacks_critical, { parameter: }] unless face.nil? || CRITICAL_FACES.cover?(face)
      end
    end

    # Nothing named, or the key of a line the template declares
    def declared?(key, *place)
      key.nil? || Array(character_fields_settings.dig(*place)).any? { |line| line.is_a?(Hash) && line["key"] == key }
    end

    def unarmed_strike_errors(strike)
      return [] if strike.nil?
      return [] if valid_unarmed_strike?(strike)

      [[:invalid_weapon_attacks_unarmed_strike, {}]]
    end

    def valid_unarmed_strike?(strike)
      strike.is_a?(Hash) && (strike.keys - UNARMED_STRIKE_PARAMETERS).empty? && valid_label?(strike["name"]) &&
        strike["damage"].is_a?(Integer) && !strike["damage"].negative? && strike["damage_type"].is_a?(String)
    end

    def label_errors(label)
      return [] if label.nil? || valid_label?(label)

      [[:invalid_weapon_attacks_label, { count: LABEL_MAX_LENGTH }]]
    end
  end
end
