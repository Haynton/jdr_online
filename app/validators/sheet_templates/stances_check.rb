module SheetTemplates
  # The stances a player's character may take (character_fields.stances, CharacterStances: the rage): each one a key,
  # a label in the words of the game, a short help, the key of the resource of a class it spends (resource, given by
  # the effect resources of an option), the action of the turn it spends in a fight (turn_action, optional) and the
  # damage defenses it grants while it lasts (damage_defenses, as the effect of an option: ChoiceEffects::GrantedDefenses)
  # and the bonus it adds to the damage of the weapon attacks made with one ability (weapon_damage_bonus: the rage, +2
  # to the attacks of Strength; by_level, a number for each level of the class giving the resource)
  class StancesCheck < Check
    PARAMETERS = %w[key label help resource turn_action damage_defenses weapon_damage_bonus].freeze
    MAX_STANCES = 8
    MAX_LEVELS = 30

    def call
      stances = @sheet_template.character_fields.to_h["stances"]
      return [] if stances.nil?
      return [[:invalid_stances, { count: MAX_STANCES }]] unless valid_list?(stances)

      stances.flat_map { |stance| stance_errors(stance) } + duplicate_errors(stances)
    end

    private

    def valid_list?(stances)
      stances.is_a?(Array) && stances.all?(Hash) && stances.size.between?(1, MAX_STANCES)
    end

    def stance_errors(stance)
      key = stance["key"].to_s
      errors = (stance.keys - PARAMETERS).map { |parameter| [:unknown_stance_parameter, { key:, parameter: }] }
      errors << [:invalid_stance, { key: }] unless valid_stance?(stance)
      errors
    end

    def valid_stance?(stance)
      valid_key?(stance["key"]) && valid_label?(stance["label"]) && resource_keys.include?(stance["resource"]) &&
        valid_options?(stance)
    end

    # What it may leave out: the action of its turn, its help, its defenses, its bonus to the damage
    def valid_options?(stance)
      (stance["turn_action"].nil? || turn_action?(stance["turn_action"])) &&
        (stance["help"].nil? || stance["help"].is_a?(String)) &&
        (stance["damage_defenses"].nil? || ChoiceEffects::GrantedDefenses.valid_value?(stance["damage_defenses"])) &&
        (stance["weapon_damage_bonus"].nil? || valid_damage_bonus?(stance["weapon_damage_bonus"]))
    end

    def valid_damage_bonus?(bonus)
      levels = bonus["by_level"] if bonus.is_a?(Hash)
      valid_key?(bonus.to_h["ability"]) && levels.is_a?(Array) && levels.size.between?(1, MAX_LEVELS) &&
        levels.all?(Integer) && (bonus.keys - %w[ability by_level]).empty?
    end

    # The keys of the resources the options of the lists of the sheet give
    def resource_keys
      @resource_keys ||= declared_resources.filter_map { |resource| resource["key"] if resource.is_a?(Hash) }
    end

    def declared_resources
      character_fields.flat_map do |field|
        field["effects"].to_h.values.flat_map { |effects| Array(effects.to_h["resources"]) }
      end
    end

    def duplicate_errors(stances)
      stances.pluck("key").tally.select { |_key, count| count > 1 }.keys.map { |key| [:duplicate_stance, { key: }] }
    end
  end
end
