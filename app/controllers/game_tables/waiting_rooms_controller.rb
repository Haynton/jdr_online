# The waiting page of a player who joined a table its game master still prepares (decision of 29 November: the
# invitation link works from the invitation step). The table centred on the usual background, like the invitation;
# the page listens to the table (GameTableChannel) and refreshes when the game master finishes its creation
# (GameTable#finish_creation!): it then sends the player on to their character. Only an accepted player of the table
# (404 for anyone else, the game master and a pending invitation included)
module GameTables
  class WaitingRoomsController < ApplicationController
    layout "auth"

    def show
      @participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
      @game_table = @participation.game_table
      @stream_position = LiveStreamMessage.last_position(GameTableChannel.stream_name_for(@game_table))
      @game_table.reload # read after its number: a creation finished meanwhile is shown, or asked again by the page
      redirect_to new_game_table_character_path(@game_table) unless @participation.waiting_for_table?
    end
  end
end
