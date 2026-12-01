module TurnByTurns
  class StripSender
    def initialize(game_table)
      @game_table = game_table
    end

    def to_everyone
      to_game_master
      to_players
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
      I18n.with_locale(participation.live_locale) do
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, audience,
          target: "game-room-combat-strip", partial: "game_rooms/combat_strip", locals: { rolled: },
          assigns: { game_room: GameRoom.new(participation) }
        )
      end
    end
  end
end
