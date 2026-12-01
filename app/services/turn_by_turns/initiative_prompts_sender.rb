module TurnByTurns
  class InitiativePromptsSender
    def initialize(game_table)
      @game_table = game_table
    end

    def call
      @game_table.participations.player.accepted.includes(:user).each { |participation| to(participation) }
    end

    # One player only: the window of another one, maybe typing a roll, stays as it is
    def to(participation)
      I18n.with_locale(participation.live_locale) do
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, participation,
          target: GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID, partial: "game_rooms/initiative_prompt",
          locals: { game_table: @game_table, awaited: PlayerInitiative.new(participation).awaited? }
        )
      end
    end
  end
end
