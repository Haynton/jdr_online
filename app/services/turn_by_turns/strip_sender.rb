module TurnByTurns
  class StripSender
    def initialize(game_table)
      @game_table = game_table
    end

    def to_everyone
      to_game_master
      to_players
    end

    # A change of the board: the game master's strip shows every creature of the board, in or out of a turn by turn;
    # the players' strips change with the board only during one
    def after_board_change(rolled: nil)
      to_game_master(rolled:)
      to_players if TurnByTurn.exists?(game_table_id: @game_table.id)
    end

    def to_game_master(rolled: nil)
      participation = @game_table.participations.includes(:user).find_by(role: :game_master)
      send_to(participation, GameTableChannel::GAME_MASTER_AUDIENCE, rolled:) if participation
    end

    def to_players
      @game_table.participations.player.accepted.includes(:user).each do |participation|
        send_to(participation, participation)
      end
    end

    private

    def send_to(participation, audience, rolled: nil)
      forget_the_turn_by_turn(participation)
      I18n.with_locale(participation.live_locale) do
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, audience,
          target: "game-room-combat-strip", partial: "game_rooms/combat_strip", locals: { rolled: },
          assigns: { game_room: GameRoom.new(participation) }
        )
      end
    end

    # Read afresh before drawing: the table of the participation may be another copy in memory
    def forget_the_turn_by_turn(participation)
      [@game_table, participation.game_table].uniq(&:object_id).each(&:forget_the_turn_by_turn)
    end
  end
end
