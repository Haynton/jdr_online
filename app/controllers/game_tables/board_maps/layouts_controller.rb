# The drawing of the map of the board, changed by the game master in the map editor of the game room (decision of 29
# November: the tools of the map editor in the game; the players see the changes at « Terminer », all at once): its
# floors, walls, doors, objects and blocked zones. The drawing of the map of the table changes for good
# (ChangedInPlay, checked by MapLayoutValidator), then each page of the table gets it again (BoardLayoutSender). The
# game master of the table only, a drawn map on the board; 422 when the drawing is refused
module GameTables
  module BoardMaps
    class LayoutsController < ApplicationController
      include TableOfGameMaster
      include BoardMapOfTable

      before_action :set_board_map

      def update
        raise ActiveRecord::RecordNotFound unless @board_map.drawn?

        drawing = JSON.parse(params.require(:layout))
        return head :unprocessable_content unless drawing.is_a?(Hash) && @board_map.change_drawing_in_play(drawing)

        BoardLayoutSender.new(@game_table).call
        head :no_content
      rescue JSON::ParserError
        head :unprocessable_content
      end
    end
  end
end
