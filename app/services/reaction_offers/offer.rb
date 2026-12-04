module ReactionOffers
  # A creature has just hit a player's character (a line creature_attack_hit): while the turns run, when the character
  # has a spell to cast out of its turn (Choices: « Bouclier »), the line waits for the answer of its player, and the
  # window is sent to them, on their own stream. A hit still awaited on the same character is let go: the window
  # shows the last one only
  class Offer
    def initialize(line)
      @line = line
      @game_table = line.game_table
    end

    def call
      token = target_token
      player = token && TurnByTurns::TurnActionsSender.player_of(token.character)
      return unless player && @game_table.turn_by_turn&.running? && Choices.new(token).call.any?

      let_go_the_older(player)
      @line.update!(event_params: @line.event_params.merge("reaction" => AWAITED))
      Screens.new(@game_table).to_player(player)
    end

    private

    def target_token
      return unless @line.event_key == DiceRolls::CreatureAttackRecorder::EVENT_KEYS[:hit]

      token = BoardToken.find_by(id: @line.event_params["target_token_id"])
      token if token&.character&.pc?
    end

    def let_go_the_older(player)
      older = ReactionOffers.awaited_line_for(player)
      older&.update!(event_params: older.event_params.merge("reaction" => IGNORED))
    end
  end
end
