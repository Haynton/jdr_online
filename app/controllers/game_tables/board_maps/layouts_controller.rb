# The map of the board, changed by the game master in the map editor of the game room (decision of 29 November: the
# tools of the map editor in the game; the players see the changes at « Terminer », all at once): its drawing (floors,
# walls, doors, objects, blocked zones, traps, the way it is made), the size of its grid and its picture, and its
# tokens put, moved or taken away. The drawing of the map of the table changes for good (ChangedInPlay, checked by
# MapLayoutValidator), the tokens are those in play (BoardTokensEditor), all or nothing; then each page of the table
# gets them again: its drawing only (BoardLayoutSender, BoardTokensSender), or the whole board when its size, its way
# or its picture changed (BoardMapChanger), the game master in the answer. The game master of the table only, a drawn
# map on the board; 422 when something is refused
module GameTables
  module BoardMaps
    class LayoutsController < ApplicationController
      include TableOfGameMaster
      include BoardMapOfTable

      before_action :set_board_map

      def update
        raise ActiveRecord::RecordNotFound unless @board_map.drawn?

        drawing = JSON.parse(params.require(:layout))
        @board_redrawn = board_redrawn?(drawing)
        changed_characters = save_changes(drawing, JSON.parse(params[:tokens] || "{}"))
        return head :unprocessable_content unless changed_characters

        send_to_every_page(changed_characters)
        render formats: :turbo_stream
      rescue JSON::ParserError
        head :unprocessable_content
      end

      private

      # The characters whose tokens changed, or nil when nothing was saved
      def save_changes(drawing, tokens)
        return nil unless drawing.is_a?(Hash) && tokens.is_a?(Hash)

        @tokens_editor = BoardTokensEditor.new(@game_table, @board_map)
        GameMap.transaction do
          # The turn by turn locked first, as everywhere: then the tokens, never the other way round
          TurnByTurn.lock.find_by(game_table_id: @game_table.id)
          characters = @board_map.change_drawing_in_play(drawing, **grid_and_picture) &&
                       @tokens_editor.call(**tokens.slice("added", "removed", "moved", "shown").symbolize_keys)
          characters || raise(ActiveRecord::Rollback)
        end
      end

      def grid_and_picture
        { columns: params[:columns]&.to_i, rows: params[:rows]&.to_i, picture: params[:picture].presence }
      end

      # Another size, another way of making it, a new picture, a map still hidden from the players (shown now, at
      # « Terminer »): the whole board drawn again on every page
      def board_redrawn?(drawing)
        params[:picture].present? || grid_resized? || way_changed?(drawing) || !@game_table.board_map_shown?
      end

      def grid_resized?
        sent_size = [params[:columns], params[:rows]].map(&:to_i)
        params[:columns].present? && sent_size != [@board_map.columns, @board_map.rows]
      end

      def way_changed?(drawing)
        drawing.is_a?(Hash) && drawing["mode"] != @board_map.layout["mode"]
      end

      def send_to_every_page(changed_characters)
        send_the_strips if @game_table.turn_by_turn
        return BoardMapChanger.new(@game_table, @board_map).call if @board_redrawn

        BoardLayoutSender.new(@game_table).call
        send_tokens_to_players(changed_characters)
      end

      def send_the_strips
        strips = TurnByTurns::StripSender.new(@game_table)
        strips.to_game_master(rolled: @tokens_editor.rolled_keys)
        strips.to_players
        prompts = TurnByTurns::InitiativePromptsSender.new(@game_table)
        @tokens_editor.awaited_participations.each { |participation| prompts.to(participation) }
      end
    end
  end
end
