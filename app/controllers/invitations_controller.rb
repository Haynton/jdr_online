# The invitation link a game master sends to the players (/invitations/:token). Anyone with the link sees who
# invites them to which table. A visitor gets a page like the sign in pages (auth layout, decision: centred, without
# the cover), signs up or in first, and Devise brings them back here (stored location); a signed in user gets the
# table over its cover, beside their navigation.
# Opening the link changes nothing: "Join the table" (join) makes the user a player, then they make their character;
# while the game master still prepares the table (decision of 29 November: the link works from the invitation step),
# they wait on the waiting page first. A link that was regenerated shows "This link no longer works".
# Signed in or not, the table is shown centred on the usual background of the page, like the sign in pages (decision
# of 29 November: not over its cover)
class InvitationsController < ApplicationController
  skip_before_action :authenticate_user!, only: :show
  before_action :set_game_table
  before_action :redirect_if_already_at_table

  layout "auth"

  def show
    return if user_signed_in?

    store_location_for(:user, request.fullpath)
    render :visitor
  end

  # An invitation by username to the same table, not answered yet, is accepted by the same click
  def join
    participation = @game_table.participations.find_or_initialize_by(user: current_user)
    participation.update!(role: :player, status: :accepted)
    redirect_to joined_path(participation), flash: { screen_reader_notice: t(".joined", name: @game_table.name) }
  end

  private

  def set_game_table
    @game_table = GameTable.find_by(invite_token: params[:token])
    render :invalid, status: :not_found unless @game_table
  end

  def joined_path(participation)
    return game_table_waiting_room_path(@game_table) if participation.waiting_for_table?

    new_game_table_character_path(@game_table)
  end

  def redirect_if_already_at_table
    return unless user_signed_in? && @game_table.participations.accepted.exists?(user: current_user)

    redirect_to game_tables_path(table: @game_table.id)
  end
end
