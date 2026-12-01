module TurnByTurns
  class GameMasterStripSender
    def initialize(game_table)
      @game_table = game_table
    end

    def call(rolled: nil)
      participation = @game_table.participations.includes(:user).find_by(role: :game_master)
      return unless participation

      I18n.with_locale(participation.user.locale || I18n.default_locale) do
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
          target: "game-room-combat-strip", partial: "game_rooms/combat_strip", locals: { rolled: },
          assigns: { game_room: GameRoom.new(participation) }
        )
      end
    end
  end
end
