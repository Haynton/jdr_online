# The map of the board, changed by the game master in the map editor of the game room (decision of 29 November: the
# tools of the map editor in the game; the players see the changes at « Terminer », all at once): its drawing (floors,
# walls, doors, objects, blocked zones, traps) and its tokens put or taken away. The drawing of the map of the table
# changes for good (ChangedInPlay, checked by MapLayoutValidator), the tokens are those in play (BoardTokensEditor),
# all or nothing; then each page of the table gets them again (BoardLayoutSender, BoardTokensSender), the game master
# in the answer. The game master of the table only, a drawn map on the board; 422 when something is refused
module GameTables
  module BoardMaps
    class LayoutsController < ApplicationController
      include TableOfGameMaster
      include BoardMapOfTable

      before_action :set_board_map

      def update
        raise ActiveRecord::RecordNotFound unless @board_map.drawn?

        changed_characters = save_changes(JSON.parse(params.require(:layout)), JSON.parse(params[:tokens] || "{}"))
        return head :unprocessable_content unless changed_characters

        BoardLayoutSender.new(@game_table).call
        send_tokens_to_players(changed_characters)
        render "game_tables/board_tokens/show", formats: :turbo_stream
      rescue JSON::ParserError
        head :unprocessable_content
      end

      private

      # The characters whose tokens changed, or nil when nothing was saved
      def save_changes(drawing, tokens)
        return nil unless drawing.is_a?(Hash) && tokens.is_a?(Hash)

        tokens_editor = BoardTokensEditor.new(@game_table, @board_map)
        GameMap.transaction do
          characters = @board_map.change_drawing_in_play(drawing) &&
                       tokens_editor.call(added: tokens["added"], removed: tokens["removed"])
          characters || raise(ActiveRecord::Rollback)
        end
      end
    end
  end
end
