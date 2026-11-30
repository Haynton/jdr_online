# A player whose character is finished comes into the game: the game rooms of the table show them at once (strip of
# the fighters), without a refresh (Anthony's report)
module CharacterArrival
  extend ActiveSupport::Concern

  included do
    after_update_commit :refresh_rooms_of_the_table, if: :just_completed?
  end

  private

  def just_completed?
    pc? && complete? && saved_change_to_status?
  end

  def refresh_rooms_of_the_table
    Turbo::StreamsChannel.broadcast_refresh_to(game_table)
  end
end
