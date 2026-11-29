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
      redirect_to invitation_return_path,
                  flash: { screen_reader_notice: t(".removed", username: participation.user.username) }
    end

    private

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
