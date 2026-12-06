# The game master invites players by their username from the summary of the creation, or takes an invitation back.
# An invited player stays pending until they accept (their side comes with joining a table)
module GameTables
  class PlayerInvitationsController < ApplicationController
    include TableOfGameMaster
    include InvitationReturnPath

    def create
      @player_invitation = PlayerInvitation.new(game_table: @game_table, username: typed_username)
      return render_with_error unless @player_invitation.save

      # For screen readers only: on screen, the player shows in the list, marked as pending
      redirect_to invitation_return_path,
                  flash: { screen_reader_notice: t(".invited", username: @player_invitation.invited_username) }
    end

    # Pending or accepted, any player of the draft: the game master is never in this list
    def destroy
      participation = @game_table.participations.player.find(params[:id])
      participation.destroy
      notice = t(".removed", username: participation.user.username)
      return answer_in_the_game_room(notice) if params[:back_to] == "game_room"

      redirect_to invitation_return_path, flash: { screen_reader_notice: notice }
    end

    private

    # The room is never reloaded for an action: its list of participants is drawn again in place, in its language
    def answer_in_the_game_room(notice)
      respond_to do |format|
        format.turbo_stream { @game_table.in_its_language { render turbo_stream: game_room_removal_streams(notice) } }
        format.html { redirect_to invitation_return_path, flash: { screen_reader_notice: notice } }
      end
    end

    def game_room_removal_streams(notice)
      flash.now[:screen_reader_notice] = notice
      game_room = GameRoom.new(current_user.participations.find_by!(game_table: @game_table))
      [turbo_stream.replace("game-room-settings-participants", partial: "game_rooms/settings/participant_list",
                                                               locals: { game_room: }),
       turbo_stream.append_all("body", partial: "shared/flashes", formats: :html)]
    end

    # The field typed in is named recipient (Safari offered its saved logins in a field named username); the buttons
    # of the list of players send username
    def typed_username
      invitation = params.expect(player_invitation: %i[username recipient])
      invitation[:recipient].presence || invitation[:username]
    end

    # The page it was sent from again, its field showing why the invitation was refused
    def render_with_error
      @game_table = GameTable.includes(participations: { user: { avatar_attachment: :blob } }).find(@game_table.id)
      return render "game_tables/summaries/show", status: :unprocessable_content unless from_table_settings?

      @sections = TableSettingsSections.new(@game_table)
      @section = "players"
      render "game_tables/table_settings/show", status: :unprocessable_content
    end
  end
end
