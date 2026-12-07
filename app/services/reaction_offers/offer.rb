module ReactionOffers
  # A creature has just hit a player's character (a line creature_attack_hit): while the turns run, when the character
  # has a spell to cast out of its turn (Choices: « Bouclier »), the line waits for the answer of its player, the
  # window is sent to them, on their own stream, and the wait to the game master. A hit still awaited on the same
  # character is let go: the window shows the last one only. A critical hit offers none: no reaction makes it miss
  class Offer
    def initialize(line)
      @line = line
      @game_table = line.game_table
    end

    def call
      token = target_token
      player = token && TurnByTurns::TurnActionsSender.player_of(token.character)
      return unless player && @game_table.turn_by_turn&.running? && Choices.new(token).call.any?

      older = let_go_the_older(player)
      @line.update!(event_params: @line.event_params.merge("reaction" => AWAITED))
      send_the_screens(player, older)
    end

    private

    def target_token
      return unless @line.event_key == DiceRolls::CreatureAttackRecorder::EVENT_KEYS[:hit]
      return if @line.event_params["critical"]

      token = BoardToken.find_by(id: @line.event_params["target_token_id"])
      token if token&.character&.pc?
    end

    # The hit it lets go, nil without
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
