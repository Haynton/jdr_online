# The rules of a table saved from the settings of the game room (game_rooms/settings/_rules: the starting level and the
# ways to play the rules of its template, the rules of the game room). Back to the room with the window open on them.
# Since the creation in three steps (decision of 29 November), the rules are also set in the window of the settings of
# the table (GameTables::TableSettingsController), which accepts the same fields (TableSettingsParams)
module GameTables
  class SettingsController < ApplicationController
    include TableOfGameMaster
    include TableSettingsParams

    def update
      @game_table.assign_attributes(table_rules_params)
      return redirect_to room_settings_path, alert: @game_table.errors.full_messages.to_sentence unless @game_table.save

      redirect_to room_settings_path, notice: t(".saved")
    end

    private

    def room_settings_path
      game_table_path(@game_table, settings: "rules")
    end
  end
end
