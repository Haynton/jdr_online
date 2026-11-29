# A new invitation link, asked for from the summary or from the window of the settings: the old one stops working
# (shared by mistake, sent to the wrong person)
module GameTables
  class InviteTokensController < ApplicationController
    include TableOfGameMaster
    include InvitationReturnPath

    def update
      @game_table.regenerate_invite_token
      # The new link shows in its field: the message is for screen readers only
      redirect_to invitation_return_path, flash: { screen_reader_notice: t(".regenerated") }
    end
  end
end
