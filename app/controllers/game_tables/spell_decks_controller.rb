module GameTables
  # The deck of spells of a character, loaded in its frame once « Sorts » opens it (game_rooms/_spell_deck_on_opening):
  # a player their own, with the token whose turn it is when they cast on their turn; the game master the deck of any
  # player, read only. Anyone else, another player's deck or a turn that is no longer theirs: a 404
  class SpellDecksController < ApplicationController
    include VariesOnTurboFrame

    plays_in_table_language

    def show
      @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      @character = @participation.game_table.characters.pc.complete.find(params[:character_id])
      @read_only = @participation.game_master?
      return if @read_only

      @hand = params[:hand].present?
      raise ActiveRecord::RecordNotFound unless @character == @participation.character

      @token = casting_token if params[:board_token_id].present?
    end

    private

    # The token their strip names for the turn (TurnPanelHelper#player_turn_token), when it is still the one asked for
    def casting_token
      token = helpers.player_turn_token(GameRoom.new(@participation))
      asked = token&.id == params[:board_token_id].to_i && token.character == @character
      raise ActiveRecord::RecordNotFound unless asked

      token
    end
  end
end
