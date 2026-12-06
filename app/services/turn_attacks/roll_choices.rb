module TurnAttacks
  # What a player chose for the d20 of their attack, in « Attaquer » or « Réaction » (decisions of Anthony, 6 December):
  # its mode (advantage, ToHitMode), a bonus of the situation (a cover) and a die added or taken away (Bénédiction
  # +1d4, Fléau −1d4: BONUS_DICE, its sign and its sides). Nothing chosen is none; a bonus out of SITUATIONAL_BONUSES or
  # a die not in BONUS_DICE refuses the attack (WeaponAttack::Refused)
  RollChoices = Data.define(:mode_key, :situational_bonus, :bonus_die)

  class RollChoices
    SITUATIONAL_BONUSES = -10..10
    BONUS_DICE = { "+1d4" => [1, 4], "-1d4" => [-1, 4] }.freeze

    def self.none = new(mode_key: nil, situational_bonus: 0, bonus_die: nil)

    def self.from(params)
      bonus = Integer(params[:situational_bonus].presence || 0, exception: false)
      die = params[:bonus_die].presence
      raise WeaponAttack::Refused unless SITUATIONAL_BONUSES.cover?(bonus) && (die.nil? || BONUS_DICE.key?(die))

      new(mode_key: params[:mode_key].presence, situational_bonus: bonus, bonus_die: die)
    end
  end
end
