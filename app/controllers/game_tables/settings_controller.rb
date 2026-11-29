# The second step of a table: the settings that depend on the template chosen at the first step: the starting level
# of the characters, asked only when the template has levels (GameTable#asks_starting_level?), and the ways to play
# the rules the template offers (TableRules: the scores of the abilities, the hit points of the next levels, the
# starting equipment). On a draft, Continue opens the next step; on a table ready (its "Game settings"), Save shows
# the same page again
module GameTables
  class SettingsController < ApplicationController
    include TableOfGameMaster
    include TableSettingsParams

    def edit
    end

    # On a draft, its message is for screen readers only: the next step shows. On a table ready, it floats: nothing
    # else says the settings were saved. Sent from the panel of the game room (back_to), back to the room
    def update
      @game_table.assign_attributes(table_rules_params)
      return render :edit, status: :unprocessable_content unless @game_table.save
      return redirect_to ready_table_settings_path, notice: t(".saved") unless @game_table.draft?

      @game_table.reach_creation_step(GameTable.next_creation_step("settings"))
      redirect_to edit_game_table_catalog_path(@game_table), flash: { screen_reader_notice: t(".saved") }
    end

    private

    def ready_table_settings_path
      return edit_game_table_settings_path(@game_table) unless params[:back_to] == "game_room"

      game_table_path(@game_table, settings: "rules")
    end
  end
end
