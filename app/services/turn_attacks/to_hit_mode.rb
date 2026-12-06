module TurnAttacks
  # The mode of the d20 of a player's weapon attack: the one they chose (advantage) and the one the template gives a
  # long range (long_range_mode: disadvantage); two modes that keep opposite dice cancel out (Anthony's request of
  # 6 December). A mode the template does not declare refuses the attack (WeaponAttack::Refused)
  class ToHitMode
    def initialize(game_table, chosen_key)
      @modes = Array(game_table.dice_rolls["modes"])
      @long_range_key = game_table.weapon_attack_rules["long_range_mode"]
      @chosen_key = chosen_key.presence
    end

    # The mode of the dice for a target at this status (TurnAttacks::Targets: :normal or :long), nil for one die
    def for(status)
      modes = [chosen, (mode_of(@long_range_key) if status == :long)].compact.uniq
      modes.first if modes.map { |mode| mode["keep"] }.uniq.one?
    end

    private

    def chosen
      return unless @chosen_key

      mode_of(@chosen_key) or raise WeaponAttack::Refused
    end

    def mode_of(key)
      @modes.find { |mode| mode["key"] == key }
    end
  end
end
