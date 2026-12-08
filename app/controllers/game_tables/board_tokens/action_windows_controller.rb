# The window of the game master's actions for one fighter of the turns (mockup turn-bottom.html, actionWindow):
# « Jouer Gobelin » opens it for the creature that plays, « Faire réagir » for the creature picked on the board or in
# the strip, or for the player who plays. Loaded into its frame when it opens (game_rooms/_action_window). The game
# master only, a token of the board in the strip: anything else is a 404
module GameTables
  module BoardTokens
    class ActionWindowsController < ApplicationController
      include BoardMapOfTable

      plays_in_table_language

      def show
        participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless participation.game_master?

        @game_room = GameRoom.new(participation)
        @game_table = participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        @group = group_of_the_token or raise ActiveRecord::RecordNotFound
      end

      private

      def group_of_the_token
        key = CombatStrip.place_key(@token.character, @token)
        CombatStrip.new(@game_room).groups.find { |group| group.key == key }
      end
    end
  end
end
