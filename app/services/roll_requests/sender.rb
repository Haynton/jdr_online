module RollRequests
  # A roll the game master asks from the game room, to the whole table, to some players or to creatures of the board
  # (rolled at once by the server, their results for the game master alone): what the template offers
  # (RollRequestChoices: a field of the sheet on the die of its checks) or free dice. The request before it, still
  # open, is closed: one request at a time, the windows of the players follow the last one. Written in the feed for the
  # table (who is asked, never the difficulty), the window opens on the screen of each player asked
  class Sender
    include DiceRolls::Modes

    class InvalidRequest < StandardError; end

    # asked: participation_ids, character_ids (creatures of the board), field_key (or sides and count for free dice),
    # bonus, mode_key, difficulty, result_seen_by, damage, half_on_success, origin_token_id (Origin); own, a difficulty
    # and a mode_key by participation id when each player rolls against their own; purpose, only when the server asks
    # it itself (RollRequest::PURPOSES)
    def initialize(game_master, asked)
      @game_master = game_master
      @game_table = game_master.game_table
      @asked = asked
    end

    def call
      raise InvalidRequest, "only the game master asks a roll" unless @game_master.game_master?

      check_somebody_asked
      check_own_modes
      request = build_request
      raise InvalidRequest, request.errors.full_messages.to_sentence unless request.valid?

      save(request)
      record(request) if players.any? && !request.secret?
      roll_the_game_master_dice(request)
      Screens.new(@game_table).show(request)
      request
    end

    private

    def build_request
      declared_mode(@game_table, @asked[:mode_key].presence)
      @game_table.roll_requests.new(**die, bonus: @asked[:bonus].to_i, mode_key: @asked[:mode_key].presence,
                                           difficulty: @asked[:difficulty].presence&.to_i,
                                           result_seen_by: @asked[:result_seen_by].presence || "table",
                                           purpose: @asked[:purpose], **damage, origin_character:)
    rescue DiceRolls::Roller::InvalidRoll => error
      raise InvalidRequest, error.message
    end

    def origin_character
      Origin.new(@game_table, @asked[:origin_token_id]).character
    end

    # What the roll decides against its difficulty (a dragon's breath), nothing when no damage is written
    def damage
      text = @asked[:damage].to_s.squish.presence
      return {} unless text

      { damage: text, half_on_success: ActiveModel::Type::Boolean.new.cast(@asked[:half_on_success]) == true }
    end

    # A field of the sheet rolls one die of the checks; free dice say their own
    def die
      field_key = @asked[:field_key].presence
      return { field_key:, sides: RollRequestChoices.new(@game_table).sides, count: 1 } if field_key

      { sides: @asked[:sides].to_i, count: (@asked[:count].presence || 1).to_i }
    end

    def save(request)
      RollRequest.transaction do
        @game_table.roll_requests.open.update_all(closed_at: Time.current)
        request.save!
        players.each { |player| request.answers.create!(participation: player, **own_of(player)) }
        creatures.each { |creature| request.answers.create!(character: creature) }
      end
    end

    # The players asked, with a character made: a draft has no sheet to roll from
    def players
      @players ||= @game_table.participations.player.accepted.where(id: Array(@asked[:participation_ids]))
                              .includes(:character).order(:id).select { |player| player.character&.complete? }
    end

    # The creatures of the board asked (BoardCreatures), rolled by the server at once: their dice are the game master's
    def creatures
      @creatures ||= BoardCreatures.new(@game_table).all.select { |creature| asked_creature_ids.include?(creature.id) }
    end

    def asked_creature_ids
      Array(@asked[:character_ids]).map(&:to_i)
    end

    def own_of(player)
      own = own_asked[player.id.to_s] or return {}

      { difficulty: own[:difficulty].presence&.to_i, mode_key: own[:mode_key].presence }
    end

    def own_asked
      @own_asked ||= (@asked[:own] || {}).to_h.to_h { |id, own| [id.to_s, own.to_h.with_indifferent_access] }
    end

    def check_own_modes
      own_asked.each_value { |own| declared_mode(@game_table, own[:mode_key].presence) }
      raise InvalidRequest, "difficulty out of range" if own_asked.values.any? { |own| invalid_difficulty?(own) }
    rescue DiceRolls::Roller::InvalidRoll => error
      raise InvalidRequest, error.message
    end

    def invalid_difficulty?(own)
      own[:difficulty].present? && RollRequest::DIFFICULTIES.exclude?(own[:difficulty].to_i)
    end

    def check_somebody_asked
      raise InvalidRequest, "nobody to ask" if players.empty? && creatures.empty?
    end

    # The creatures' dice, and everyone's for a secret roll: the players never see it asked
    def roll_the_game_master_dice(request)
      answers = request.secret? ? request.answers : request.answers.select(&:creature?)
      answers.each { |answer| AnswerRoller.new(@game_master, answer).call }
    end

    def record(request)
      ChatMessage.record_event(@game_table, :roll_asked, label: RequestLabel.new(request).text,
                                                         names: players.map(&:played_name))
    end
  end
end
