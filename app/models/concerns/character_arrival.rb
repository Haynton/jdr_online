# A player whose character is finished comes into the game: the game rooms of the table show them at once (strip of
# the fighters, receivers of a gift: PartySender), without a reload (Anthony's report)
module CharacterArrival
  extend ActiveSupport::Concern

  included do
    after_update_commit :show_the_arrival, if: :just_completed?
  end

  private

  def just_completed?
    pc? && complete? && saved_change_to_status?
  end

  def show_the_arrival
    PartySender.new(game_table).call
  end
end
