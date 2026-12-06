# The answer of a player to the window of a creature that hit their character (ReactionOffers, decisions of Anthony,
# 4 December): create casts the spell chosen out of the turn (TurnSpells::Cast with the line: its reaction and its
# slot spent, its line in the feed), destroy lets it go (« Ignorer »). Only the player of the character the line
# aims at, on a line still awaited: anyone else, or a line answered, is a 404 (a 422 when two clicks cross), a spell
# refused a 422. Either way the window closes; a spell cast sends its slots and its concentration to the whole table,
# and what is left of the turn to both sides when the hit came on its own turn; one let go is written in the feed of
# the game master. The wait under the attacks of the creature goes from the quick sheet of the game master; the
# reaction spent greys « Réaction » on the card of the player (GreysReactionButton)
module GameTables
  module ChatMessages
    class ReactionsController < ApplicationController
      include SharesCharacterChanges
      include GreysReactionButton

      before_action :set_line_and_token

      def create
        TurnSpells::Cast.new(@token, params.require(:spell), params[:slot], reaction_to: @line).call
        TurnByTurns::TurnActionsSender.new(@game_table).after_reaction(@token.reload)
        shared = share_the_new_values(@token.character.reload)
        ReactionOffers::Screens.new(@game_table).to_game_master(@line)
        render turbo_stream: [closed_window, reaction_button(@token), shared].join
      rescue TurnSpells::Cast::Refused, ActionController::ParameterMissing
        head :unprocessable_content
      end

      def destroy
        closed = ActiveRecord::Base.transaction { ReactionOffers.close(@line, ReactionOffers::IGNORED) }
        return head :unprocessable_content unless closed

        record_the_reaction_let_go
        ReactionOffers::Screens.new(@game_table).to_game_master(@line)
        render turbo_stream: closed_window
      end

      private

      def set_line_and_token
        @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        @game_table = @participation.game_table
        @line = ReactionOffers.awaited_lines(@game_table).find(params[:chat_message_id])
        @token = BoardToken.find(@line.event_params["target_token_id"])
        raise ActiveRecord::RecordNotFound unless @token.character_id == @participation.character&.id
      end

      # For the game master alone, who otherwise waits: « Mirelle ne réagit pas au coup de Guerrier gobelin »
      def record_the_reaction_let_go
        ChatMessage.record_event(@game_table, "reaction_ignored", game_master_only: true,
                                                                  fighter: @line.event_params["target"],
                                                                  creature: @line.event_params["creature"])
      end

      def closed_window
        line = ReactionOffers.awaited_line_for(@participation)
        turbo_stream.replace(ReactionPromptsHelper::PROMPT_ID, partial: "game_rooms/reaction_prompt", locals: { line: })
      end
    end
  end
end
