module TurnByTurns
  # What is left of the turn of a fighter besides its moves (game_rooms/turn_panel/_actions), sent after a click to the
  # other side: the game master when the player marked one used (on top of the quick sheet of the turn), the player when
  # the game master marked or gave one back, with the buttons of the windows of the turn; both after an attack undone
  # from the feed. The one who clicked gets it in the answer to their click; a new turn draws the card afresh
  # (TurnByTurns::StripSender). The stance of the character follows, on the cards of the whole table, and the turn card
  # of its player (TurnCardSender)
  class TurnActionsSender
    # The stance to take, on the quick sheet and in the states of the turn card: the end of its id, its partial
    STANCE_PARTS = { "stance" => "game_rooms/vitals/stance" }.freeze

    # A companion is played by the player of the character it follows
    def self.player_of(character)
      (character.companion? ? character.owner_character : character).participation
    end

    def initialize(game_table)
      @game_table = game_table
    end

    def after_click(token, by_game_master:)
      return unless token.turn_actions_counted_on_its_turn?

      send_stance(token)
      TurnCardSender.new(@game_table).to_player_of(token.character)
      return send_to_game_master(token) unless by_game_master

      send_to_player(token)
    end

    # A line undone from the feed (FeedUndos): its action back on both sides; a reaction given back out of its turn
    # only on the card of its player
    def after_undo(token)
      return send_to_both_sides(token) if token.turn_actions_counted_on_its_turn?

      TurnCardSender.new(@game_table).to_player_of(token.character)
    end

    # A spell cast in answer to a hit (ReactionOffers): its action spent, on both sides when it is its turn
    def after_reaction(token)
      send_to_both_sides(token)
    end

    # Spent by the game master asking a roll from the card of its turn (RollRequests::CreatureActionSpent)
    def after_an_action_spent(token)
      send_to_both_sides(token)
    end

    private

    def send_to_both_sides(token)
      return unless token.turn_actions_counted_on_its_turn?

      send_stance(token)
      send_to_game_master(token)
      send_to_player(token)
      TurnCardSender.new(@game_table).to_player_of(token.character)
    end

    # The stance of a player's character greys or comes back with the action of the turn it takes
    # (game_rooms/vitals/_stance), on the cards of the whole table
    def send_stance(token)
      character = token.character
      return unless character.pc? && character.stances.any?

      @game_table.in_its_language do
        STANCE_PARTS.each do |part, partial|
          Turbo::StreamsChannel.broadcast_replace_to(@game_table, target: "character-#{character.id}-#{part}",
                                                                  partial:, locals: { character: })
        end
      end
    end

    def send_to_game_master(token)
      send_to(token, GameTableChannel::GAME_MASTER_AUDIENCE, game_master: true)
    end

    def send_to(token, audience, game_master:)
      return unless audience

      @game_table.in_its_language do
        Turbo::StreamsChannel.broadcast_replace_to(
          @game_table, audience,
          target: "turn-actions-#{token.id}", attributes: { method: :morph },
          partial: "game_rooms/turn_panel/actions", locals: { token:, game_master: }
        )
      end
    end

    # Its cases, and the buttons of the windows of the turn, which grey with them (game_rooms/turn_panel/_drawers)
    def send_to_player(token)
      player = player_of(token.character)
      send_to(token, player, game_master: false)
      return unless player

      @game_table.in_its_language do
        Turbo::StreamsChannel.broadcast_replace_to(@game_table, player, target: "turn-drawers-#{token.id}",
                                                                        attributes: { method: :morph },
                                                                        partial: "game_rooms/turn_panel/drawers",
                                                                        locals: { token: })
      end
    end

    def player_of(character) = self.class.player_of(character)
  end
end
