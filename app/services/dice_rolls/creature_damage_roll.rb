module DiceRolls
  # The damage of an attack of a creature rolled by the server: its first damage and those of other types after it
  # (« 1d10+8 tranchants + 2d4 feu », CreatureDamage.parts), a critical hit doubling the dice of all
  class CreatureDamageRoll
    Part = Data.define(:dice, :result)

    attr_reader :first, :extra

    def initialize(damage_text, critical:, random:)
      dice, *extras = CreatureDamage.parts(damage_text)
      raise Roller::InvalidRoll, "no dice in the damage: #{damage_text}" unless dice

      @critical = critical
      @random = random
      @first_dice = dice
      @first = roll(dice)
      @extra = extras.map { |extra_dice| Part.new(extra_dice, roll(extra_dice)) }
    end

    # The line says the dice of all and its total; with another damage, the share of each type: « (13 tranchants +
    # 5 feu) ». Its animation rolls the first dice, the others added to its bonus
    def first_kind = @first_dice.kind

    def line_params
      return { damage_kind: @first_dice.kind } if @extra.empty?

      { damage_kind:, notation:, bonus: @first.bonus + added, total: }
    end

    def notation = [@first, *@extra.map(&:result)].map(&:notation).join(" + ")

    def total = @first.total + added

    def damage_kind
      return @first_dice.kind if @extra.empty?

      "(#{shares.map { |total, kind| "#{total} #{kind}" }.join(' + ')})"
    end

    private

    def added = @extra.sum { |part| part.result.total }

    def shares
      [[@first.total, @first_dice.kind], *@extra.map { |part| [part.result.total, part.dice.kind] }]
    end

    def roll(dice)
      Roller.new(count: dice.count * (@critical ? 2 : 1), sides: dice.sides, bonus: dice.bonus, random: @random).call
    end
  end
end
