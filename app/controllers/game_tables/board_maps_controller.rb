module GameTables
  class BoardMapsController < ApplicationController
    include TableOfGameMaster

    # A new map drawn for the table alone, put on the board (Anthony's request: the map editor of the room opens
    # without a map on the board, to draw one in the middle of the game). Of the size and the empty drawing of a new
    # map of « Mes cartes »; hidden from the players until « Terminer » (Anthony's decision of 30 November: they keep
    # the message of an empty board meanwhile). A map already on the board (put from
    # another tab: the page of the game master does not follow the board changed elsewhere) is never replaced: the
    # board comes back and the editor opens on it
    def create
      return answer_with_the_board if @game_table.board_game_map

      blank_map = MapTemplate.new
      drawn_map = @game_table.game_maps.create!(name: t(".default_name"), columns: blank_map.columns,
                                                rows: blank_map.rows, layout: blank_map.layout)
      BoardMapChanger.new(@game_table, drawn_map, shown: false).call
      answer_with_the_board
    end

    def update
      drawn_map = @game_table.game_maps.where.not(layout: nil).find(params.require(:game_map_id))
      BoardMapChanger.new(@game_table, drawn_map).call
      answer_with_the_board
    end

    # A map still hidden from the players (new, drawn in the map editor of the room, never finished) is deleted too
    # (Anthony's decision of 30 November: « Annuler » gives back the board as it was, without an empty map left in the
    # maps of the table)
    def destroy
      hidden_map = @game_table.board_game_map unless @game_table.board_map_shown?
      BoardMapChanger.new(@game_table, nil).call
      hidden_map&.destroy!
      answer_with_the_board
    end

    private

    def answer_with_the_board
      @game_room = GameRoom.new(current_user.participations.find_by!(game_table: @game_table))
      respond_to do |format|
        format.turbo_stream { render :show }
        format.html { redirect_to game_table_path(@game_table) }
      end
    end
  end
end
