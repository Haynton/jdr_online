# Rolls dice for the game room: `count` dice of `sides` sides, plus a bonus. The server rolls, never the browser
# (rule of the project). A mode, declared by the template (character_fields.dice_rolls.modes: advantage,
# disadvantage), replaces a single die by `dice` dice and keeps the highest or the lowest of them
module DiceRolls
  class Roller
    class InvalidRoll < StandardError; end

    SIDES = [4, 6, 8, 10, 12, 20, 100].freeze
    COUNTS = 1..20
    BONUSES = -50..50
    KEPT_DIE = { "highest" => :max, "lowest" => :min }.freeze

    Result = Data.define(:count, :sides, :bonus, :mode_key, :dice, :kept, :total) do
      # The same in every language: 1d20+5, 3d6, 1d8-1
      def notation
        "#{count}d#{sides}#{bonus_notation}"
      end

      def bonus_notation
        return "+#{bonus}" if bonus.positive?

        bonus.to_s if bonus.negative?
      end
    end

    # random: given by the tests, to know the dice in advance. faces: the faces typed by hand in the panel (the tile
    # « À la main », when the table allows it: DiceRolls::Recorder), one for each die rolled, instead of rolling
    # rubocop:disable Metrics/ParameterLists -- the roll (count, sides, bonus, mode) and where its faces come from
    # (typed, or random), each named where it is called: an object around them would only hide them
    def initialize(count:, sides:, bonus: 0, mode: nil, faces: nil, random: Random.new)
      @count = count
      @sides = sides
      @bonus = bonus
      @mode = mode
      @faces = faces
      @random = random
    end
    # rubocop:enable Metrics/ParameterLists

    def call
      check_roll
      check_faces if @faces
      dice = @faces || Array.new(rolled_dice_count) { @random.rand(1..@sides) }
      kept = kept_dice(dice)
      Result.new(count: @count, sides: @sides, bonus: @bonus, mode_key: @mode&.fetch("key"), dice:, kept:,
                 total: kept.sum + @bonus)
    end

    private

    def check_roll
      raise InvalidRoll, "unknown die: d#{@sides}" unless SIDES.include?(@sides)
      raise InvalidRoll, "count out of range: #{@count}" unless COUNTS.cover?(@count)
      raise InvalidRoll, "bonus out of range: #{@bonus}" unless BONUSES.cover?(@bonus)
      raise InvalidRoll, "a mode rolls a single die" if @mode && @count != 1
    end

    def check_faces
      raise InvalidRoll, "one face for each die" unless @faces.size == rolled_dice_count
      raise InvalidRoll, "a face out of the die" unless @faces.all? { |face| (1..@sides).cover?(face) }
    end

    def rolled_dice_count
      @mode ? @mode.fetch("dice") : @count
    end

    def kept_dice(dice)
      return dice unless @mode

      [dice.public_send(KEPT_DIE.fetch(@mode.fetch("keep")))]
    end
  end
end
