module TurnByTurns
  # What is left of the turn of a fighter besides its moves (game_rooms/turn_panel/_actions), sent after a click to the
  # other side: the game master when the player marked one used (on top of the quick sheet of the turn), the player when
  # the game master marked or gave one back; both after an attack undone from the feed. The one who clicked gets it in
  # the answer to their click; a new turn draws the card afresh (TurnByTurns::StripSender)
  class TurnActionsSender
    def initialize(game_table)
      @game_table = game_table
    end

    def after_click(token, by_game_master:)
      return unless token.turn_actions_counted_on_its_turn?

      by_game_master ? send_to(token, player_of(token.character), game_master: false) : send_to_game_master(token)
    end

    # An attack undone from the feed (FeedUndos): its action back on both sides, and « Attaquer » again for the player
    def after_undo(token)
      return unless token.turn_actions_counted_on_its_turn?

      send_to_game_master(token)
      player = player_of(token.character)
      send_to(token, player, game_master: false)
      send_attack_to(token, player)
    end

    private

    def send_to_game_master(token)
      send_to(token, GameTableChannel::GAME_MASTER_AUDIENCE, game_master: true)
    end

    def send_to(token, audience, game_master:)
      return unless audience

      @game_table.in_its_language do
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, audience,
          target: "turn-actions-#{token.id}", partial: "game_rooms/turn_panel/actions", locals: { token:, game_master: }
        )
      end
    end

    def send_attack_to(token, player)
      return unless player

      @game_table.in_its_language do
        Turbo::StreamsChannel.broadcast_replace_to(@game_table, player, target: "turn-attack-#{token.id}",
                                                                        partial: "game_rooms/turn_panel/attack",
                                                                        locals: { token: })
      end
    end

    # A companion is played by the player of the character it follows
    def player_of(character)
      (character.companion? ? character.owner_character : character).participation
    end
  end
end
