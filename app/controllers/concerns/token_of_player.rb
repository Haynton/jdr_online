# The windows of the card of a player's turn (« Attaquer », « Actions », « Inventaire »; decisions of 4 December): only
# the player whose token it is, never the game master; anyone else gets a 404. Each loads into its own frame
module TokenOfPlayer
  extend ActiveSupport::Concern

  included do
    include BoardMapOfTable
    include VariesOnTurboFrame

    layout false
    before_action :set_player_and_token
  end

  private

  def set_player_and_token
    @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
    raise ActiveRecord::RecordNotFound if @participation.game_master?

    @game_table = @participation.game_table
    set_board_map
    @token = @board_map.board_tokens.find(params[:board_token_id])
    raise ActiveRecord::RecordNotFound unless @token.movable_by?(@participation)
  end
end
