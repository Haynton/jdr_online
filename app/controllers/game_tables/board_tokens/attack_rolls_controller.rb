# An attack of an NPC or an enemy on the board rolled from its quick sheet, « Toucher » or « Dégâts » (decision of
# Anthony, 2 December; DiceRolls::CreatureAttackRecorder). The game master only: anyone else, a player's token or a
# token off the board is a 404, an attack the sheet of the token does not have too, a target that is not a character of
# the players on the board too (TurnAttacks::CreatureTargets; none chosen: the roll alone); a damage without dice to
# roll is refused. The line goes to the feed of the game master alone, and the big die to their page; a hit on a
# player's character offers them their reaction (ReactionOffers::Offer). new: the window « Attaquer » of the card of
# its turn (decision of Anthony, 5 December: « choisir l'arme puis la cible comme le joueur »), its attacks then the
# characters of the players nearest first, worked out when it opens
module GameTables
  module BoardTokens
    class AttackRollsController < ApplicationController
      include BoardMapOfTable

      before_action :set_game_master_and_token

      def new
        @attacks = Array(attacks).each_with_index.select { |attack, _index| attack.is_a?(Hash) }
        @targets = TurnAttacks::CreatureTargets.new(@token).call
      end

      def create
        part = params[:part].presence_in(DiceRolls::CreatureAttackRecorder::PARTS) or raise ActiveRecord::RecordNotFound
        @chat_message = DiceRolls::CreatureAttackRecorder.new(@token, attack, part, target:).call
        ReactionOffers::Offer.new(@chat_message).call
        render formats: :turbo_stream
      rescue DiceRolls::Roller::InvalidRoll
        head :unprocessable_content
      end

      private

      def set_game_master_and_token
        participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless participation.game_master?

        @game_table = participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound if @token.character.pc?
      end

      # The attack by its place in the attacks of the sheet of the token (the order of the quick sheet)
      def attack
        index = Integer(params[:attack], exception: false)
        attack = Array(attacks)[index] if index && !index.negative?
        attack.is_a?(Hash) ? attack : raise(ActiveRecord::RecordNotFound)
      end

      def attacks
        @token.sheet_in_play[attacks_field&.dig("key")]
      end

      def target
        return if params[:target].blank?

        TurnAttacks::CreatureTargets.new(@token).find(params[:target]) or raise ActiveRecord::RecordNotFound
      end

      def attacks_field
        @game_table.npc_sheet_fields.find { |field| field["type"] == "attacks" }
      end
    end
  end
end
