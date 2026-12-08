# The strip of the fighters drawn again for each person in the room. Each strip drawn is kept (drawn_for): the page
# that asked for the change gets the same one in its answer, without drawing it a second time (the strip of the game
# master holds a quick sheet for every fighter: drawn seven times at each turn for a table of five players, before).
# The strips of a sender read the tokens and work out each fighter once (CombatStrip::Roster). At « Tour suivant », the
# players get the row of the order once on the stream of the table and the card above it only when it changes
# (to_players_on_a_new_turn): the cost of a turn no longer grows with the number of players
module TurnByTurns
  class StripSender
    def initialize(game_table)
      @game_table = game_table
      @drawn = {}
      @parts_drawn = {}
      @combat_roster = CombatStrip::Roster.new(game_table)
    end

    # The strip already drawn for this participation by this sender, nil when none was
    def drawn_for(participation)
      @drawn[participation.id]
    end

    # The parts of a player's bottom sent at a new turn, [target id, action, html], nil when none were
    def parts_drawn_for(participation)
      return unless @shared_parts

      [*@shared_parts, *@parts_drawn[participation.id]]
    end

    # The turn has passed from previous (the token that played) to the current one: the row and the name of the one who
    # plays to the whole table, then the card to those whose card changes
    def to_players_on_a_new_turn(previous:, rolled_characters: [])
      forget_the_turn_by_turn(nil)
      current = @game_table.turn_by_turn&.current_board_token
      @game_table.in_its_language do
        send_the_shared_parts
        players.each do |participation|
          next unless new_card?(participation, [previous, current].compact, rolled_characters)

          send_the_card(participation)
        end
      end
    end

    def to_everyone
      to_game_master
      to_players
    end

    # A change of the board (a token put, shown, hidden, renamed or taken away; never a move): every strip, in or out
    # of a turn by turn, the players' too, which show the creatures they see (« il faut résoudre le problème
    # d'actualisation de la barre du joueur », Anthony, 5 December: out of the turns, a creature shown or hidden
    # reached a player's strip only when their page was loaded again)
    def after_board_change(rolled: nil)
      to_game_master(rolled:)
      to_players
    end

    def to_game_master(rolled: nil)
      participation = @game_table.participations.includes(:user).find_by(role: :game_master)
      send_to(participation, GameTableChannel::GAME_MASTER_AUDIENCE, rolled:) if participation
    end

    def to_players
      players.each { |participation| send_to(participation, participation) }
    end

    def self.current_streams(_game_room, _shown)
      [{ action: :replace, target: "game-room-combat-strip", partial: "game_rooms/combat_strip",
         locals: { rolled: nil } }]
    end

    private

    def players
      @game_table.participations.player.accepted.includes(:user, :character)
    end

    def send_the_shared_parts
      no_one = Participation.new(game_table: @game_table, role: :player)
      shared_room = GameRoom.new(no_one, combat_roster: @combat_roster)
      @shared_parts = [
        [TurnCardsHelper::PLAYER_ORDER_ID, :replace, draw("game_rooms/player_turn_order_sent", shared_room)],
        [TurnCardsHelper::WHO_PLAYS_ID, :update, draw("game_rooms/player_who_plays_sent", shared_room)]
      ]
      @shared_parts.each do |target, action, html|
        Turbo::StreamsChannel.broadcast_action_to(@game_table, action:, target:, html:)
      end
    end

    # The one whose turn ended or starts plays it (their character, a companion), was rolled for on the way, or has no
    # place of their own in the order (their card is the one who plays)
    def new_card?(participation, turn_tokens, rolled_characters)
      return true if turn_tokens.any? { |token| token.movable_by?(participation) }
      return true if rolled_characters.include?(participation.character)

      !in_the_order?(participation.character)
    end

    def in_the_order?(character)
      character && @combat_roster.tokens_seen_by(game_master: true).any? do |token|
        token.character_id == character.id && token.turn_position.present?
      end
    end

    def send_the_card(participation)
      html = draw("game_rooms/player_turn_middle_sent", GameRoom.new(participation, combat_roster: @combat_roster))
      @parts_drawn[participation.id] = [[TurnCardsHelper::PLAYER_MIDDLE_ID, :replace, html]]
      Turbo::StreamsChannel.broadcast_replace_to(@game_table, participation,
                                                 target: TurnCardsHelper::PLAYER_MIDDLE_ID, html:)
    end

    def draw(partial, game_room)
      ApplicationController.render(partial:, formats: [:html], assigns: { game_room: }).strip
    end

    def send_to(participation, audience, rolled: nil)
      forget_the_turn_by_turn(participation)
      @game_table.in_its_language do
        html = @drawn[participation.id] = draw_for(participation, rolled)
        Turbo::StreamsChannel.broadcast_replace_to(@game_table, audience, target: "game-room-combat-strip", html:)
      end
    end

    def draw_for(participation, rolled)
      ApplicationController.render(partial: "game_rooms/combat_strip", locals: { rolled: }, formats: [:html],
                                   assigns: { game_room: GameRoom.new(participation, combat_roster: @combat_roster) })
    end

    # Read afresh before drawing: the table of the participation may be another copy in memory
    def forget_the_turn_by_turn(participation)
      [@game_table, participation&.game_table].compact.uniq(&:object_id).each(&:forget_the_turn_by_turn)
    end
  end
end
