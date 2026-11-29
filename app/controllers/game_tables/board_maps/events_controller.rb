# An event of the map of the board (a trap), shown to the players or hidden from them by the game master during the
# game, from the menu of its cell on the board (room_map_tools_controller.js, decision of 29 November: the same menu
# as in the map editor): the drawing of the map of the table changes for good (ChangedInPlay), then each page of the
# table gets it again (BoardLayoutSender), the players the traps shown only. The game master of the table only; 404
# for a cell without an event
module GameTables
  module BoardMaps
    class EventsController < ApplicationController
      include TableOfGameMaster
      include BoardMapOfTable

      before_action :set_board_map

      def update
        column, row = params.require(%i[column row]).map { |value| Integer(value, exception: false) }
        hidden = params[:hidden] == "true"
        raise ActiveRecord::RecordNotFound unless @board_map.drawn? && @board_map.show_event(column, row, hidden:)

        BoardLayoutSender.new(@game_table).call
        head :no_content
      end
    end
  end
end
