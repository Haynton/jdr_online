module GameTables
  class TurnByTurnsController < ApplicationController
    include TableOfGameMaster

    def create
      turn_by_turn = TurnByTurns::Starter.new(@game_table, with_initiative: params[:with_initiative] == "true").call
      redirect_to game_table_path(@game_table, initiatives_rolled: (true if turn_by_turn.with_initiative))
    rescue ActiveRecord::RecordInvalid
      redirect_to game_table_path(@game_table)
    end

    def destroy
      @game_table.turn_by_turn&.destroy!
      redirect_to game_table_path(@game_table)
    end
  end
end
