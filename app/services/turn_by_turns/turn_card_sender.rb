module TurnByTurns
  # The turn card of a player (game_rooms/_player_turn_card), sent whole to them alone, by morphing, when something on
  # it changes: an action played, a move, a state, the hit points; in the narration too, where it is their card alone.
  # A new turn comes with the strip (TurnByTurns::StripSender); nothing is sent during the preparation, nor when the
  # middle of their strip is another's card
  class TurnCardSender
    def self.to_player_of(character)
      new(character.game_table).to_player_of(character)
    end

    def initialize(game_table)
      @game_table = game_table
    end

    def to_player_of(character)
      participation = TurnActionsSender.player_of(character)
      return unless participation

      [@game_table, participation.game_table].uniq(&:object_id).each(&:forget_the_turn_by_turn)

      @game_table.in_its_language do
        html = draw_for(participation)
        next if html.blank?

        Turbo::StreamsChannel.broadcast_replace_to(@game_table, participation, target: PlayerTurnCardsHelper::CARD_ID,
                                                                               html:, attributes: { method: :morph })
      end
    end

    private

    def draw_for(participation)
      ApplicationController.render(partial: "game_rooms/player_turn_card_sent", formats: [:html],
                                   assigns: { game_room: GameRoom.new(participation) }).strip
    end
  end
end
