module TurnAttacks
  # The roll to hit of a player's weapon attack: a d20 in its mode (ToHitMode), plus the bonus of the weapon and the
  # bonus of the situation, plus or minus the die chosen (RollChoices), each rolled by the server. Its params keep for
  # the feed and the window of dice (weapon_attacks/_roll_window) the d20, the mode and the conditions that gave it,
  # the bonus and the die
  class ToHitRoll
    Result = Data.define(:d20, :mode, :mode_conditions, :choices, :bonus_die_total, :penalty) do
      def total = d20.total + bonus_die_total.to_i
      def natural = d20.kept.first

      def params
        { to_hit_roll: DiceRolls::Animation.params(d20), mode: mode&.dig("label"),
          mode_conditions: mode_conditions.presence,
          situational_bonus: choices.situational_bonus.nonzero?, **penalty.params,
          bonus_die: choices.bonus_die && { notation: choices.bonus_die, total: bonus_die_total } }.compact
      end
    end

    # What the conditions do to the d20: the modes of those of the attacker and of its target (ConditionModes), what
    # the levels of those of the attacker take from it (ToHitPenalty)
    Conditions = Data.define(:modes, :penalty)
    NO_CONDITIONS = Conditions.new(modes: [], penalty: ToHitPenalty::NONE)

    def initialize(game_table, weapon_bonus, choices, random:, conditions: NO_CONDITIONS)
      @game_table = game_table
      @condition_modes = conditions.modes
      @penalty = conditions.penalty
      @weapon_bonus = weapon_bonus
      @choices = choices
      @random = random
    end

    # status: how the weapon reaches its target (Targets: :normal or :long)
    def call(status)
      to_hit_mode = ToHitMode.new(@game_table, @choices.mode_key, @condition_modes)
      mode = to_hit_mode.for(status)
      bonus = @weapon_bonus + @choices.situational_bonus - @penalty.value
      d20 = DiceRolls::Roller.new(count: 1, sides: 20, bonus:, mode:, random: @random).call
      Result.new(d20:, mode:, mode_conditions: to_hit_mode.conditions_for(status), choices: @choices,
                 bonus_die_total: roll_the_bonus_die, penalty: @penalty)
    end

    private

    def roll_the_bonus_die
      sign, sides = RollChoices::BONUS_DICE[@choices.bonus_die]
      sign * DiceRolls::Roller.new(count: 1, sides:, random: @random).call.total if sides
    end
  end
end
