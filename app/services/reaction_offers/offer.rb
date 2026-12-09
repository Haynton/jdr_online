module ReactionOffers
  # A line has just raised a trigger on a player's character (ReactionTriggers: a hit, a damage dealt): while the turns
  # run, when the character has something that answers it (Choices: « Bouclier » to a hit), the line waits for the
  # answer of its player, the window is sent to them, on their own stream, and the wait to the game master. A line
  # still awaited on the same character is let go: the window shows the last one only
  class Offer
    def initialize(line)
      @line = line
      @game_table = line.game_table
    end

    def call
      trigger = ReactionOffers.trigger_of(@line)
      token = target_token if trigger
      player = token && TurnByTurns::TurnActionsSender.player_of(token.character)
      return unless player && @game_table.turn_by_turn&.running? && Choices.new(token, trigger:).any?

      older = let_go_the_older(player)
      @line.update!(event_params: @line.event_params.merge("reaction" => AWAITED))
      send_the_screens(player, older)
    end

    private

    def target_token
      token = BoardToken.find_by(id: @line.event_params["target_token_id"])
      token if token&.character&.pc?
    end

    # The line it lets go, nil without
    def let_go_the_older(player)
      older = ReactionOffers.awaited_line_for(player)
      older&.update!(event_params: older.event_params.merge("reaction" => IGNORED))
      older
    end

    def send_the_screens(player, older)
      screens = Screens.new(@game_table)
      screens.to_player(player)
      screens.to_game_master(older) if older
      screens.to_game_master(@line)
    end
  end
end
