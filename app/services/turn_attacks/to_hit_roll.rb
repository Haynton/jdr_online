module TurnAttacks
  # The roll to hit of a player's weapon attack: a d20 in its mode (ToHitMode), plus the bonus of the weapon and the
  # bonus of the situation, plus or minus the die chosen (RollChoices), each rolled by the server. Its params keep for
  # the feed and the window of dice (weapon_attacks/_roll_window) the d20, the mode, the bonus and the die
  class ToHitRoll
    Result = Data.define(:d20, :mode, :choices, :bonus_die_total) do
      def total = d20.total + bonus_die_total.to_i
      def natural = d20.kept.first

      def params
        { to_hit_roll: DiceRolls::Animation.params(d20), mode: mode&.dig("label"),
          situational_bonus: choices.situational_bonus.nonzero?,
          bonus_die: choices.bonus_die && { notation: choices.bonus_die, total: bonus_die_total } }.compact
      end
    end

    def initialize(game_table, weapon_bonus, choices, random:)
      @game_table = game_table
      @weapon_bonus = weapon_bonus
      @choices = choices
      @random = random
    end

    # status: how the weapon reaches its target (Targets: :normal or :long)
    def call(status)
      mode = ToHitMode.new(@game_table, @choices.mode_key).for(status)
      d20 = DiceRolls::Roller.new(count: 1, sides: 20, bonus: @weapon_bonus + @choices.situational_bonus, mode:,
                                  random: @random).call
      Result.new(d20:, mode:, choices: @choices, bonus_die_total: roll_the_bonus_die)
    end

    private

    def roll_the_bonus_die
      sign, sides = RollChoices::BONUS_DICE[@choices.bonus_die]
      sign * DiceRolls::Roller.new(count: 1, sides:, random: @random).call.total if sides
    end
  end
end
