module RollRequests
  # A player rolls what the game master asked of them, or the game master rolls for a player who waits (« Lancer pour
  # eux »): the server rolls the die of the request, plus the modifier of the field on the sheet of the character
  # (FieldTypes#roll_modifier) and the bonus the game master added, with its mode. Dice typed by hand only where the
  # table allows them, and only by the player. The result goes to the feed for those the request names
  # (result_seen_by; a creature's, the game master alone), the window of the player and the follow-up of the game
  # master show it. A saving throw of
  # concentration failed ends it (RollRequest#concentration?, ConcentrationLoss)
  class AnswerRoller
    include DiceRolls::Modes

    def initialize(roller, answer, faces: nil, random: Random.new)
      @roller = roller
      @answer = answer
      @request = answer.roll_request
      @game_table = @request.game_table
      @faces = faces
      @random = random
    end

    def call
      check_roller
      result = roll
      fill(result)
      record(result)
      Screens.new(@game_table).rolled(@answer)
      SaveDamage.new(@request, random: @random).call
      ConcentrationLoss.new(character).call if @request.concentration? && @answer.outcome == :failure
      @answer
    end

    private

    def check_roller
      raise DiceRolls::Roller::InvalidRoll, "not yours to roll" unless @roller == @answer.participation || game_master?
      raise DiceRolls::Roller::InvalidRoll, "the request is closed" if @request.closed?
      return if @faces.nil?
      raise DiceRolls::Roller::InvalidRoll, "dice typed by hand are off" unless @game_table.manual_dice_rolls?
      raise DiceRolls::Roller::InvalidRoll, "the game master never types for a player" if game_master?
    end

    def game_master?
      @roller.game_master? && @roller.game_table_id == @game_table.id
    end

    def roll
      DiceRolls::Roller.new(count: @request.count, sides: @request.sides, bonus: @answer.modifier,
                            mode: @request.mode, faces: @faces, random: @random).call
    end

    def character
      @answer.roller
    end

    # Rolled meanwhile (another tab of the player, or the game master for them): the first roll stays
    def fill(result)
      now = Time.current
      filled = RollRequestAnswer.awaited.where(id: @answer.id)
                                .update_all(total: result.total, notation: notation(result, @request.mode),
                                            dice: result.dice, rolled_at: now, updated_at: now)
      raise DiceRolls::Roller::InvalidRoll, "rolled meanwhile" if filled.zero?

      @answer.reload
    end

    def record(result)
      ChatMessage.record_event(@game_table, event_key, **Audience.new(@request, @answer.participation).line_of(@answer),
                                                       character: character.name, label: @request.label,
                                                       notation: @answer.notation,
                                                       **DiceRolls::Animation.params(result))
    end

    def event_key
      @request.free_dice? ? :free_dice_answered : :roll_answered
    end
  end
end
