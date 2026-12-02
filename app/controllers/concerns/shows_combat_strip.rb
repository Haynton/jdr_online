module ShowsCombatStrip
  private

  def show_combat_strip(rolled: nil)
    @game_room = GameRoom.new(current_user.participations.find_by!(game_table: @game_table))
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("game-room-combat-strip", partial: "game_rooms/combat_strip",
                                                                            locals: { rolled: })
      end
      format.html { redirect_to game_table_path(@game_table) }
    end
  end
end
