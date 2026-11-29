# The second step of the creation of a draft, named "Invitation" in the band (its key stays summary): the table over
# its cover, its invitation link and the players invited. Continue leads to « Préparer ma campagne », the last step,
# which finishes the creation (decision of 29 November). Once the table is ready, its players are handled in the
# section Players of the window of its settings: this page leads there
module GameTables
  class SummariesController < ApplicationController
    include TableOfGameMaster

    layout "table_creation"
    before_action :leave_a_ready_table

    # The invited players with their user, for their avatars and usernames: no query per player
    def show
      @game_table = GameTable.includes(participations: { user: { avatar_attachment: :blob } }).find(@game_table.id)
      @player_invitation = PlayerInvitation.new(game_table: @game_table)
    end

    # For screen readers only: the next step shows
    def update
      @game_table.reach_creation_step(GameTable.next_creation_step("summary"))
      redirect_to game_table_preparation_path(@game_table), flash: { screen_reader_notice: t(".saved") }
    end

    private

    def leave_a_ready_table
      redirect_to game_table_table_setting_path(@game_table, "players") unless @game_table.draft?
    end
  end
end
