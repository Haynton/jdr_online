# The turn of a player's character stops while the game master decides on the attack of opportunity its walk offered
# (ReactionOffers::CreatureReachLeft, decision of Anthony, 9 December): its moves and actions are refused with a bubble
# until « Attaquer » or « Ignorer » of his gold card
module WaitsForAReaction
  extend ActiveSupport::Concern

  included do
    include AnswersInTheRoom
  end

  private

  def wait_for_the_game_master_reaction
    return unless ReactionOffers.awaited_against?(@token)

    answer_in_the_room(alert: t("game_rooms.reaction_pause.waiting"))
  end
end
