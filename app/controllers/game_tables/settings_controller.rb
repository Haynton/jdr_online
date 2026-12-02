# The rules of a table saved from the settings of the game room (game_rooms/settings/_rules: the starting level and the
# ways to play the rules of its template, the rules of the game room), at each change: the answer only tells screen
# readers that it is saved, the room stays as it is. Without JavaScript, back to the room with the window open on them.
# Since the creation in three steps (decision of 29 November), the rules are also set in the window of the settings of
# the table (GameTables::TableSettingsController), which accepts the same fields (TableSettingsParams)
module GameTables
  class SettingsController < ApplicationController
    include TableOfGameMaster
    include TableSettingsParams

    def update
      @game_table.assign_attributes(table_rules_params)
      return redirect_to room_settings_path, alert: @game_table.errors.full_messages.to_sentence unless @game_table.save

      respond_to do |format|
        format.turbo_stream { render turbo_stream: turbo_stream.update("game-room-rules-status", t(".saved")) }
        format.html { redirect_to room_settings_path, notice: t(".saved") }
      end
    end

    private

    def room_settings_path
      game_table_path(@game_table, settings: "rules")
    end
  end
end
