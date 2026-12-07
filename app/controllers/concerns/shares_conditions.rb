# A condition given or taken in play (« Esquive », « À terre »): to the whole table for a character of a player, to the
# game master alone for a creature (a companion)
module SharesConditions
  extend ActiveSupport::Concern
  include SharesCreatureVitals

  private

  def share_the_conditions(character)
    return CharacterValuesSender.new(character).to_the_table if character.pc?

    send_creature_vitals_to_the_game_master(character)
  end
end
