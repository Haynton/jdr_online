# A player of a table its game master still prepares has nothing to make yet: the pages of the character and of the
# game room send them to the waiting page (GameTables::WaitingRoomsController), which opens their character once the
# table is ready. Redirected, it gives what redirect_to gives (an action stops with return if); nil otherwise
module WaitsForTable
  extend ActiveSupport::Concern

  private

  def redirect_if_waiting_for_table(participation)
    return unless participation.waiting_for_table?

    redirect_to game_table_waiting_room_path(participation.game_table)
  end
end
