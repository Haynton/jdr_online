# The strip of the fighters in the answer: the one just sent to the person (@strips_sent, PassesTheTurn) when there
# is one, for a player the parts of their bottom sent at the new turn, else drawn here
module ShowsCombatStrip
  private

  def show_combat_strip(rolled: nil)
    @game_room = GameRoom.new(current_user.participations.find_by!(game_table: @game_table))
    respond_to do |format|
      format.turbo_stream { render turbo_stream: combat_strip_stream(rolled) }
      format.html { redirect_to game_table_path(@game_table) }
    end
  end

  def combat_strip_stream(rolled)
    drawn = @strips_sent&.drawn_for(@game_room.participation)
    return turbo_stream.replace("game-room-combat-strip", drawn) if drawn

    parts = @strips_sent&.parts_drawn_for(@game_room.participation)
    return parts.map { |target, action, html| turbo_stream.action(action, target, html) } if parts

    turbo_stream.replace("game-room-combat-strip", partial: "game_rooms/combat_strip", locals: { rolled: })
  end
end
