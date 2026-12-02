module GameTables
  class TurnOrdersController < ApplicationController
    include TableOfGameMaster

    def update
      return head :not_found unless @game_table.turn_by_turn

      TurnByTurns::Order.new(@game_table).reorder(Array(params[:token_ids]))
      TurnByTurns::StripSender.new(@game_table).to_everyone
      head :no_content
    rescue TurnByTurns::Order::InvalidOrder
      head :unprocessable_content
    end
  end
end
