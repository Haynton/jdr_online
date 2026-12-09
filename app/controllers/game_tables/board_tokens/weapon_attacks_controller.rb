# A weapon attack of a player on their turn (decisions of Anthony, 4 December), from the window « Attaquer » of the
# card of their turn: new loads into the window the weapons they hold and the creatures each reaches, worked out when
# it opens (TurnAttacks::Targets); create attacks (TurnAttacks::WeaponAttack). Only the player of the token whose turn
# it is: anyone else is a 404 (BoardToken#movable_by?, the game master included: they roll their creatures from the
# quick sheet). A refused attack (out of its turn, its action used, a target out of reach) shows the window again with
# why, a 422. A done one goes in the feed of the table, takes the hit points at once (to the game master's page) and
# spends the action of the turn (to the card of the player and the quick sheet of the game master). Its dice show in a
# window, to the player and to the game master (weapon_attacks/_roll_window)
module GameTables
  module BoardTokens
    class WeaponAttacksController < ApplicationController
      include TokenOfPlayer
      include ShowsAttackDice
      include WaitsForAReaction

      before_action :wait_for_the_game_master_reaction, only: :create

      before_action :set_lines_and_condition_offers, only: :new

      def new; end

      def create
        @result = TurnAttacks::WeaponAttack.new(@token, params.require(:line), params.require(:target))
                                           .with_choices(TurnAttacks::RollChoices.from(params))
                                           .taking_condition(params[:taken_condition]).call
        send_the_changes
        render formats: :turbo_stream
      rescue TurnAttacks::WeaponAttack::Refused, ActionController::ParameterMissing
        set_lines_and_condition_offers
        @refused = true
        render :new, status: :unprocessable_content
      end

      private

      # The conditions the character may take with the attack (TurnAttacks::TakenConditions: Reckless Attack)
      def set_lines_and_condition_offers
        @lines = CharacterSheets::WeaponAttacks.new(@token.character).call
        @condition_offers = TurnAttacks::TakenConditions.new(@token.character).offers
        @aimed_id = params[:target].presence&.to_i || TurnAttacks::LastTarget.new(@token).id
      end

      # A condition taken goes to the whole table with the other values of the character
      def send_the_changes
        send_the_attack_to_the_game_master(@result)
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        CharacterValuesSender.new(@token.character.reload).to_the_table if params[:taken_condition].present?
      end
    end
  end
end
