# The creatures of the board offered in « À qui » of the window « Demander un jet » (RollRequests::BoardCreatures),
# loaded each time it opens: the board changes during the game. The game master of the table only, a 404 for anyone
# else
module GameTables
  class RollCreaturesController < ApplicationController
    def index
      game_master = current_user.participations.accepted.game_master.find_by!(game_table_id: params[:game_table_id])
      @board_creatures = RollRequests::BoardCreatures.new(game_master.game_table)
      @creatures = @board_creatures.all
    end
  end
end
