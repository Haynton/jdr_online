# The invitation link and the invitations by username are handled from the last step of the creation (its summary),
# from the section Players of the window of the settings of the table, and a player is removed from the settings of
# the game room too. Their actions bring back to where they were sent from: back_to "table_settings" for the window,
# "game_room" for the room (its window of the settings open again on Participants), the summary otherwise
module InvitationReturnPath
  extend ActiveSupport::Concern

  private

  def from_table_settings?
    params[:back_to] == "table_settings"
  end

  def invitation_return_path
    return game_table_table_setting_path(@game_table, "players") if from_table_settings?
    return game_table_path(@game_table, settings: "participants") if params[:back_to] == "game_room"

    game_table_summary_path(@game_table)
  end
end
