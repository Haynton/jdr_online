module TurnAttacks
  # The mode of the d20 of an attack: the one the player chose (advantage), the one the template gives a long range
  # (long_range_mode: disadvantage) and those the conditions of the attacker and of its target give (ConditionModes);
  # modes that keep opposite dice cancel out (Anthony's request of 6 December). A mode the player chose that the
  # template does not declare refuses the attack (WeaponAttack::Refused)
  class ToHitMode
    # condition_modes: ConditionModes::Mode
    def initialize(game_table, chosen_key, condition_modes = [])
      @modes = Array(game_table.dice_rolls["modes"])
      @long_range_key = game_table.weapon_attack_rules["long_range_mode"]
      @chosen_key = chosen_key.presence
      @condition_modes = condition_modes
    end

    # The mode of the dice for a target at this status (TurnAttacks::Targets: :normal or :long), nil for one die
    def for(status)
      modes = [chosen, (mode_of(@long_range_key) if status == :long), *from_conditions].compact.uniq
      modes.first if modes.map { |mode| mode["keep"] }.uniq.one?
    end

    # The labels of the conditions that gave the mode (« À terre »), none when the modes cancel out
    def conditions_for(status)
      mode = self.for(status)
      return [] unless mode

      @condition_modes.select { |condition_mode| condition_mode.key == mode["key"] }.map(&:condition).uniq
    end

    private

    def chosen
      return unless @chosen_key

      mode_of(@chosen_key) or raise WeaponAttack::Refused
    end

    def from_conditions
      @condition_modes.map { |condition_mode| mode_of(condition_mode.key) }
    end

    def mode_of(key)
      @modes.find { |mode| mode["key"] == key }
    end
  end
end
