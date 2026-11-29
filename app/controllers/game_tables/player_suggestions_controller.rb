# Usernames suggested while the game master types the one of a player to invite (the step Invitation, the section
# Players of the settings of a table): their friends first, never someone already at the table.
# In HTML, the list under the field (player_picker_controller.js): each one with their avatar, under « Vos amis » or
# « Autres joueurs », and a button that invites them. In JSON, the usernames alone
module GameTables
  class PlayerSuggestionsController < ApplicationController
    include TableOfGameMaster

    def index
      respond_to do |format|
        format.html { render partial: "game_tables/player_suggestions/list", locals: list_locals }
        format.json { render json: suggester.call }
      end
    end

    private

    # The suggestions by title, only those that hold someone, and the sentence of an empty list: nothing typed yet,
    # or nothing that matches
    def list_locals
      friends, others = suggester.suggestions.partition(&:friend)
      groups = { "friends" => friends, "others" => others }.reject { |_title, suggestions| suggestions.empty? }
      empty_key = params[:query].to_s.strip.empty? ? "type_a_username" : "no_match"
      { game_table: @game_table, groups: groups, empty_key: empty_key, back_to: params[:back_to] }
    end

    def suggester
      UsernameSuggester.new(typed_text: params[:query], excluded_users: @game_table.participations.select(:user_id),
                            friends_first_of: current_user)
    end
  end
end
