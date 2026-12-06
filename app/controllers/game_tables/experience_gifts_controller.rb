# The game master gives experience points to a player's character, or takes some away (a mistake undone), from its
# sheet in the game room (decision of 29 November, when the table counts them: TableProgression; taken away since
# 6 December): the amount typed or picked (game_rooms/_experience), given by « Donner » or taken away by « Retirer »,
# never below 0. The players never see their points (decision of 29 November): the line of the chat is for the game
# master only, and only its points are drawn again in the window of the sheet, the amount kept (morphing: the
# window stays where it was scrolled). Only the game master of the table, for a complete character of a player, at a
# table that counts experience (a 404 otherwise)
module GameTables
  class ExperienceGiftsController < ApplicationController
    include TableOfGameMaster

    AMOUNTS = (1..CharacterExperience::EXPERIENCE_LIMIT)

    def create
      character = @game_table.characters.pc.complete.find(params[:character_id])
      raise ActiveRecord::RecordNotFound unless character.counts_experience?
      return head(:unprocessable_content) unless AMOUNTS.cover?(step)

      changed = change_points(character)
      # Nothing to take away at 0: the window comes back as it was, nothing written
      record(character, changed) unless changed.zero?
      answer(character)
    end

    private

    def step
      params[:amount].to_i
    end

    # Only the points change, kept within their limits by give_experience: written alone, so that a sheet made with
    # an older template never stops them. The points really changed (fewer than the step when they reach 0)
    def change_points(character)
      before = character.experience_points
      character.give_experience(params[:direction] == "take" ? -step : step)
      character.update_columns(experience_points: character.experience_points)
      character.experience_points - before
    end

    def record(character, changed)
      key = changed.positive? ? :experience_given : :experience_taken
      ChatMessage.record_event(@game_table, key, game_master_only: true, character: character.name,
                                                 count: changed.abs)
    end

    def answer(character)
      respond_to do |format|
        format.turbo_stream { render turbo_stream: points_again(character) }
        format.html do
          redirect_to game_table_character_sheet_path(@game_table, character, experience_step: step), status: :see_other
        end
      end
    end

    def points_again(character)
      turbo_stream.update(helpers.level_grant_id(character), method: :morph, partial: "game_rooms/level_grant",
                                                             locals: { character:, game_table: @game_table })
    end
  end
end
