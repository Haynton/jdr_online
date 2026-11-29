# A trap of the map of the board dragged by the game master outside the map editor of the game room (Anthony's
# request: it moves like a token): the drawing of the map of the table changes for good (ChangedInPlay#move_event),
# then each page of the table gets it again (BoardLayoutSender), the players the traps shown only. The game master of
# the table only; 404 for a cell without a trap, 422 for a cell outside the grid or holding a trap already
module GameTables
  module BoardMaps
    class EventMovesController < ApplicationController
      include TableOfGameMaster
      include BoardMapOfTable

      before_action :set_board_map

      def update
        from = cell_param(:column, :row)
        raise ActiveRecord::RecordNotFound unless @board_map.drawn? && event_at?(from)
        return head :unprocessable_content unless @board_map.move_event(from, cell_param(:to_column, :to_row))

        BoardLayoutSender.new(@game_table).call
        head :no_content
      end

      private

      def cell_param(column_key, row_key)
        params.require([column_key, row_key]).map { |value| Integer(value, exception: false) }
      end

      def event_at?(cell)
        Array(@board_map.layout["events"]).any? { |event| event.values_at("column", "row") == cell }
      end
    end
  end
end
