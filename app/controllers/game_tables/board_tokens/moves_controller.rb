# A token dragged to another cell of the board (decision of 27 November): the game master moves any token, anywhere
# but on another token; a player only the token of their own character and those of its companions, and only where a
# way leads, stopping before a token they cannot see (TokenMovement#walk_as_a_player). During the turns, a player moves
# a token only on its turn, within what is left of its moves (decision of 3 December). Only a person accepted at the
# table; a token they may not move is a 404, a cell refused or a move out of its turn a 422. The one who moved gets
# the tokens drawn again at once (a player's may have stopped short of the cell dropped on); the players see the new
# place (BoardTokensSender), and so does the game master when a player moved: the page of the game master follows only
# its own clicks otherwise.
# A player's token that walks on an event of the map (a trap) tells the game master alone (MapEvents::Trigger); a
# creature of the game master that leaves the reach of a player's character offers its attack of opportunity
# (ReactionOffers::ReachLeft)
module GameTables
  module BoardTokens
    class MovesController < ApplicationController
      include BoardMapOfTable
      include SharesConditions
      include WaitsForAReaction

      before_action :set_participation_and_token
      before_action :wait_for_the_game_master_reaction, unless: -> { @participation.game_master? }

      def update
        column, row = params.require(%i[column row]).map { |value| Integer(value, exception: false) }
        return head :unprocessable_content unless column && row && its_turn_to_move?

        walk = move_to(column, row)
        return head :unprocessable_content unless walk

        offer_what_the_move_raises(walk)
        send_the_new_place
        render(@participation.game_master? ? "game_tables/board_tokens/show" : "update", formats: :turbo_stream)
      end

      private

      # A player's walk tells the game master what it met; a creature moved by him may leave a player's reach
      def offer_what_the_move_raises(walk)
        return ReactionOffers::ReachLeft.new(@token, walk.first).call if @participation.game_master?

        tell_the_game_master_what_it_met(walk)
      end

      def set_participation_and_token
        @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        @game_table = @participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound unless @token.movable_by?(@participation) && map_seen?
      end

      # A map still hidden from the players (drawn in the map editor of the room, until « Terminer »): none for them
      def map_seen?
        @game_table.board_map_seen_by(game_master: @participation.game_master?).present?
      end

      def its_turn_to_move?
        @participation.game_master? || !@token.turns_running? || @token.its_turn?
      end

      # The cells the token goes over, nil when it may not stop there: straight there for the game master (his
      # creature spends its moves on its turn, never stopped), the way of a player otherwise
      def move_to(column, row)
        return @token.walk_as_a_player(column, row) unless @participation.game_master?

        @token.move_as_the_game_master(column, row)
      end

      # A trap walked on (MapEvents::Trigger), a hidden creature bumped into (CreaturesInTheWay): in his chat alone
      def tell_the_game_master_what_it_met(walk)
        MapEvents::Trigger.new(@token, walk).call
        ReactionOffers::CreatureReachLeft.new(@token, walk).call
        creature = @token.creature_bumped_into
        return unless creature

        ChatMessage.record_event(@game_table, :hidden_creature_bumped, game_master_only: true,
                                                                       character: @token.character.name,
                                                                       creature: creature.numbered_name)
      end

      # What is left of the moves goes to the game master, his own drop too (the card of his creature's turn); a token
      # that stood up, its conditions
      def send_the_new_place
        sender = BoardTokensSender.new(@game_table)
        sender.call([@token.character])
        sender.send_game_master_tokens unless @participation.game_master?
        TurnByTurns::MovementSender.new(@game_table).after_player_drop(@token)
        share_the_conditions(@token.character) if @token.stood_up?
      end
    end
  end
end
