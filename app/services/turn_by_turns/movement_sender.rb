module TurnByTurns
  # What is left of the moves of the fighter whose turn it is (game_rooms/turn_panel/_movement), sent again when it
  # changes without a reload of the room: after a player's drop, to the game master (the player gets it in the answer
  # to their drop, and their turn card, TurnCardSender); after the inventory changed what the character carries (the
  # weight slows it), to its player and to the game master. A table setting or a level up reloads the room, which
  # draws it afresh
  class MovementSender
    def initialize(game_table)
      @game_table = game_table
    end

    def to_game_master(token)
      send_to(token, GameTableChannel::GAME_MASTER_AUDIENCE) if token.moves_counted_on_its_turn?
    end

    def after_player_drop(token)
      to_game_master(token)
      TurnCardSender.new(@game_table).to_player_of(token.character) if token.moves_counted_on_its_turn?
    end

    # A dash undone from the feed (FeedUndos::GeneralAction): to its player and the game master
    def after_undo(token)
      return unless token.moves_counted_on_its_turn?

      player = TurnByTurns::TurnActionsSender.player_of(token.character)
      send_to(token, player) if player
      send_to(token, GameTableChannel::GAME_MASTER_AUDIENCE)
      TurnCardSender.new(@game_table).to_player_of(token.character)
    end

    def after_inventory_change(character)
      token = TurnByTurn.find_by(game_table_id: @game_table.id)&.current_board_token
      return unless token&.character_id == character.id && token.moves_counted_on_its_turn?

      send_to(token, character.participation)
      send_to(token, GameTableChannel::GAME_MASTER_AUDIENCE)
    end

    private

    def send_to(token, audience)
      @game_table.in_its_language do
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, audience,
          target: "turn-movement-#{token.id}", attributes: { method: :morph },
          partial: "game_rooms/turn_panel/movement", locals: { token: }
        )
      end
    end
  end
end
