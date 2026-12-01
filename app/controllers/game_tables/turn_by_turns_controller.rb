module GameTables
  class TurnByTurnsController < ApplicationController
    include TableOfGameMaster

    def create
      turn_by_turn = TurnByTurns::Starter.new(@game_table, with_initiative: params[:with_initiative] == "true").call
      show_the_strip(just_rolled: turn_by_turn.with_initiative)
    rescue ActiveRecord::RecordInvalid
      show_the_strip(just_rolled: false)
    end

    def destroy
      @game_table.turn_by_turn&.destroy!
      show_the_strip(just_rolled: false)
    end

    private

    def show_the_strip(just_rolled:)
      @game_room = GameRoom.new(current_user.participations.find_by!(game_table: @game_table))
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace("game-room-combat-strip", partial: "game_rooms/combat_strip",
                                                                              locals: { just_rolled: })
        end
        format.html { redirect_to game_table_path(@game_table) }
      end
    end
  end
end
