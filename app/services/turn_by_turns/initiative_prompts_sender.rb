module TurnByTurns
  class InitiativePromptsSender
    def initialize(game_table)
      @game_table = game_table
    end

    def call
      @game_table.participations.player.accepted.includes(:user, :character).each { |participation| to(participation) }
    end

    # One player only: the window of another one, maybe typing a roll, stays as it is. The initiative of their panel
    # « Dés » goes with it: both are there while the roll is awaited. Once rolled, the window shows the die (rolled:)
    def to(participation, rolled: nil)
      forget_the_turn_by_turn(participation)
      @game_table.in_its_language do
        send_the_window(participation, rolled)
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, participation,
          target: GameRoomDiceHelper::INITIATIVE_ID, partial: "game_rooms/panels/dice_initiative",
          locals: { game_room: GameRoom.new(participation) }
        )
      end
    end

    def self.current_streams(game_room, _shown)
      dice_initiative = { action: :replace, target: GameRoomDiceHelper::INITIATIVE_ID,
                          partial: "game_rooms/panels/dice_initiative", locals: { game_room: } }
      return [dice_initiative] if game_room.game_master?

      [initiative_prompt(game_room), dice_initiative]
    end

    def self.initiative_prompt(game_room)
      { action: :replace, target: GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID,
        partial: "game_rooms/initiative_prompt",
        locals: { game_table: game_room.game_table, participation: game_room.participation,
                  awaited: PlayerInitiative.new(game_room.participation).awaited? } }
    end
    private_class_method :initiative_prompt

    private

    def send_the_window(participation, rolled)
      Turbo::StreamsChannel.broadcast_replace_to(
        @game_table, participation,
        target: GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID, partial: "game_rooms/initiative_prompt",
        locals: { game_table: @game_table, participation:, rolled:,
                  awaited: PlayerInitiative.new(participation).awaited? }
      )
    end

    # Read afresh before drawing: the table of the participation may be another copy in memory
    def forget_the_turn_by_turn(participation)
      [@game_table, participation.game_table].uniq(&:object_id).each(&:forget_the_turn_by_turn)
    end
  end
end
