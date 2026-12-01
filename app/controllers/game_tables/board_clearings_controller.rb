module GameTables
  class BoardClearingsController < ApplicationController
    include TableOfGameMaster
    include BoardMapOfTable

    before_action :set_board_map

    # Each token leaves the turn by turn first (TurnByTurns::Visibility: the turn passes on if it was its)
    def create
      tokens = @board_map.board_tokens.includes(:character).to_a
      TurnByTurns::Visibility.leave_all(tokens)
      @board_map.board_tokens.delete_all
      send_tokens_to_players(tokens.map(&:character).uniq)
      TurnByTurns::StripSender.new(@game_table).to_everyone if @game_table.turn_by_turn
      @game_room = GameRoom.new(current_user.participations.find_by!(game_table: @game_table))
      respond_to do |format|
        format.turbo_stream { render :show }
        format.html { redirect_to game_table_path(@game_table) }
      end
    end
  end
end
