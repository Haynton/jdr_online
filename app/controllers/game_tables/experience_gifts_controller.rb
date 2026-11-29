# The game master gives experience points to a player's character, from its quick sheet in the game room (decision of
# 29 November, when the table counts them: TableProgression). The players never see their points (decision of 29
# November): the line of the chat is for the game master only, and only the page of the game master is refreshed, to
# show the points and the level they reach. Only the game master of the table, for a complete character of a player,
# at a table that counts experience (a 404 otherwise)
module GameTables
  class ExperienceGiftsController < ApplicationController
    include TableOfGameMaster

    AMOUNTS = (1..CharacterExperience::EXPERIENCE_LIMIT)

    def create
      character = @game_table.characters.pc.complete.find(params[:character_id])
      raise ActiveRecord::RecordNotFound unless character.counts_experience?

      amount = params[:amount].to_i
      return head(:unprocessable_content) unless AMOUNTS.cover?(amount)

      # Only the points change, kept within their limit by give_experience: written alone, so that a sheet made with
      # an older template never stops them
      character.give_experience(amount)
      character.update_columns(experience_points: character.experience_points)
      ChatMessage.record_event(@game_table, :experience_given, game_master_only: true, character: character.name,
                                                               count: amount)
      render turbo_stream: turbo_stream.refresh(request_id: nil)
    end
  end
end
