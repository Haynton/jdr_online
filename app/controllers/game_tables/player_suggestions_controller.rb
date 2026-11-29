# Usernames suggested while the game master types the one of a player to invite (the step Invitation, the section
# Players of the settings of a table): their friends first, never someone already at the table.
# In HTML, the list under the field (player_picker_controller.js): each one with their avatar, « Votre ami » and a
# button that invites them. In JSON, the usernames alone
module GameTables
  class PlayerSuggestionsController < ApplicationController
    include TableOfGameMaster

    def index
      respond_to do |format|
        format.html do
          render partial: "game_tables/player_suggestions/list",
                 locals: { game_table: @game_table, suggestions: suggester.suggestions, back_to: params[:back_to] }
        end
        format.json { render json: suggester.call }
      end
    end

    private

    def suggester
      UsernameSuggester.new(typed_text: params[:query], excluded_users: @game_table.participations.select(:user_id),
                            friends_first_of: current_user)
    end
  end
end
