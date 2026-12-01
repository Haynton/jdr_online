module GameTables
  class TurnByTurnsController < ApplicationController
    include TableOfGameMaster

    def create
      TurnByTurns::Starter.new(@game_table, with_initiative: params[:with_initiative] == "true").call
      redirect_to game_table_path(@game_table)
    rescue ActiveRecord::RecordInvalid
      redirect_to game_table_path(@game_table)
    end

    def destroy
      @game_table.turn_by_turn&.destroy!
      redirect_to game_table_path(@game_table)
    end
  end
end
