# An attack of opportunity of a player while another fighter plays, from the window « Réaction » of their card
# (decision of Anthony, 5 December): TurnAttacks::WeaponAttack with opportunity: true (a melee weapon, a creature
# within its reach, the reaction spent). Only the player of the token (TokenOfPlayer). A refused one (on its own turn,
# its reaction used, a target out of reach) shows the window again with why, a 422. A done one goes in the feed,
# takes the hit points at once (to the game master's page) and greys « Réaction » on the card. What the player chose
# for the d20 (TurnAttacks::RollChoices) as in « Attaquer », its dice in their window (ShowsAttackDice)
module GameTables
  module BoardTokens
    class OpportunityAttacksController < ApplicationController
      include TokenOfPlayer
      include GreysReactionButton
      include ShowsAttackDice

      def create
        @result = TurnAttacks::WeaponAttack.new(@token, params.require(:line), params.require(:target),
                                                opportunity: true)
                                           .with_choices(TurnAttacks::RollChoices.from(params)).call
        send_the_attack_to_the_game_master(@result)
        TurnByTurns::TurnCardSender.to_player_of(@token.character)
        render turbo_stream: [reaction_button(@token.reload), attack_dice_stream(@result, game_master: false)]
      rescue TurnAttacks::WeaponAttack::Refused, ActionController::ParameterMissing
        @refused = true
        render "game_tables/board_tokens/reactions/new", status: :unprocessable_content
      end
    end
  end
end
