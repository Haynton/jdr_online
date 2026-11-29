# The panel of the map editor of the game room (the tabs « Construire » and « Mise en scène » of the map editor:
# floors, walls and doors, objects; characters, creatures, traps), loaded in a lazy frame only when the game master
# opens the editor (decision of 29 November: the room does not get heavier for a game master who changes nothing). The
# game master of the table only
module GameTables
  module BoardMaps
    class EditorsController < ApplicationController
      include TableOfGameMaster
      include BoardMapOfTable

      before_action :set_board_map

      def show
        raise ActiveRecord::RecordNotFound unless @board_map.drawn?

        render partial: "game_rooms/map_editor_build_tools", locals: { board_map: @board_map }
      end
    end
  end
end
