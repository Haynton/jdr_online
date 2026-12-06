# The difficulties offered in the window « Demander un jet » (RollRequests::Difficulties), loaded each time it opens:
# the characters and the creatures of the board change during the game. The game master of the table only, a 404
# for anyone else
module GameTables
  class RollDifficultiesController < ApplicationController
    def index
      game_master = current_user.participations.accepted.game_master.find_by!(game_table_id: params[:game_table_id])
      @offers = RollRequests::Difficulties.new(game_master.game_table).call
    end
  end
end
