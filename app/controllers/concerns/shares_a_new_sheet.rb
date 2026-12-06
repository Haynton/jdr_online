# A player's character changed beyond its values, from the window of the game room (a level reached, its spells, its
# class choices or weapon masteries): its player gets « Ma fiche » again (game_rooms/sheet_again), the table its new
# values and the strip of the fighters, the game master the level of its window. Never a reload of the rooms
module SharesANewSheet
  extend ActiveSupport::Concern
  include SharesCharacterChanges

  private

  def answer_with_the_new_sheet
    share_the_new_sheet
    respond_to do |format|
      format.turbo_stream do
        @game_room = GameRoom.new(@character.participation)
        render "game_rooms/sheet_again", locals: { game_room: @game_room }
      end
      format.html { redirect_to game_table_path(@character.game_table), status: :see_other }
    end
  end

  def share_the_new_sheet
    share_the_new_values(@character.reload)
    TurnByTurns::StripSender.new(@character.game_table).to_everyone
    LevelGrantSender.new(@character).to_game_master
  end
end
