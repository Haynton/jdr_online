module RollRequests
  # The damage a saving throw decides (RollRequest#damage: a dragon's breath), once everyone asked has rolled, or when
  # the game master closes the request (those who rolled): rolled once by the server, all of it to those who failed,
  # half of it to those who succeeded when the request says so, each against the defenses of its type
  # (TurnAttacks::DamageTaken). Each target its line, undone from the feed as a creature's damage. Under the lock of
  # the request: the last two answers at once deal it once
  class SaveDamage
    ROLLED = "save_damage_rolled".freeze
    DEALT_KEYS = { failure: "save_damage_failed", success: "save_damage_halved" }.freeze
    # A feature that took it all away (Evasion): its line, nothing to undo
    AVOIDED = "save_damage_avoided".freeze

    def initialize(request, closing: false, random: Random.new)
      @request = request
      @random = random
      @game_table = request.game_table
      @closing = closing
    end

    def call
      return unless @request.deals_damage?

      wounded = RollRequest.transaction { deal }
      send_the_wounded(wounded) if wounded
    end

    private

    def deal
      @request.lock!
      answers = @request.answers.reload.select(&:rolled?)
      return if answers.empty? || already_dealt? || (!@closing && @request.answers.any?(&:awaited?))

      roll = DiceRolls::CreatureDamageRoll.new(@request.damage, critical: false, random: @random)
      record_the_roll(roll)
      shares = SaveDamageShare.new(@request)
      answers.filter_map { |answer| wound(answer, roll, shares.of(answer)) }
    end

    def already_dealt?
      @game_table.chat_messages.where(event_key: ROLLED)
                 .exists?(["event_params->>'roll_request_id' = ?", @request.id.to_s])
    end

    def record_the_roll(roll)
      ChatMessage.record_event(@game_table, ROLLED, game_master_only: @request.secret?, roll_request_id: @request.id,
                                                    label:, notation: roll.notation, total: roll.total,
                                                    damage_kind: roll.damage_kind)
    end

    # The token of the character that rolled on the board, its share of the damage taken; nil when it takes none
    def wound(answer, roll, share)
      token = board_token(answer.roller)
      return unless share && token && TurnAttacks::DamageTaken.applies_to?(token)
      return avoid(answer, token, share.feature) if share.part.zero?

      damage = TurnAttacks::DamageTaken.new(token, damage_type(roll.first_kind))
      extra = roll.extra.map { |part| [(part.result.total * share.part).floor, damage_type(part.dice.kind)] }
      taken = damage.take((roll.first.total * share.part).floor, extra:)
      record_the_line(answer, DEALT_KEYS.fetch(answer.outcome), token, feature: share.feature, **taken)
      damage.record_death_saves
      token
    end

    # Its line, and no token: nothing taken, nothing to send
    def avoid(answer, token, feature)
      record_the_line(answer, AVOIDED, token, feature:)
      nil
    end

    def record_the_line(answer, event_key, token, **params)
      ChatMessage.record_event(@game_table, event_key,
                               game_master_only: @request.secret? || answer.creature?,
                               roll_request_id: @request.id, label:, damage_text: @request.damage,
                               target: token.numbered_name, target_token_id: token.id, **params.compact)
    end

    def label = RequestLabel.new(@request).text

    def board_token(character)
      BoardToken.find_by(character:, game_map_id: @game_table.board_game_map_id)
    end

    def damage_type(kind)
      field = @game_table.npc_sheet_fields.find { |candidate| candidate["type"] == FieldTypes::Attacks::KEY }
      FieldTypes.of(field).damage_type_named(kind, field) if field
    end

    # Their new hit points to the table (a player's character) or to the game master (a creature), and the saving
    # throw of concentration of the first player's character hurt while concentrating: one request at a time
    def send_the_wounded(tokens)
      players, creatures = tokens.map { |token| token.character.reload }.partition(&:pc?)
      players.each { |character| CharacterValuesSender.new(character).to_the_table }
      creatures.each { |character| send_to_the_game_master(character) }
      concentrating = players.select(&:concentration_spell)
      ConcentrationSave.new(concentrating.to_h { |character| [character, wound_of(character)] }).call
    end

    def send_to_the_game_master(character)
      @game_table.in_its_language do
        streams = ApplicationController.render(partial: "game_tables/npcs/vitals_streams", formats: [:turbo_stream],
                                               locals: { character: })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
      end
    end

    def wound_of(character)
      line = @game_table.chat_messages.where(event_key: DEALT_KEYS.values)
                        .where("event_params->>'roll_request_id' = ?", @request.id.to_s)
                        .find { |candidate| candidate.event_params["target_token_id"] == board_token(character)&.id }
      line&.event_params&.dig("damage")
    end
  end
end
