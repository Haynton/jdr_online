# Where a field of a template shows in the game room, said by the field itself (its setting game_room, a list of
# places), never found by its key (decision of 2 December: the room keeps its shape, the template decides what fills
# it). defense: the gold box beside the name (the armour class, of a character and of a creature; one at most);
# subtitle: the line under the name (the class, the species); quick_stat: the values of « Ma fiche » beside it;
# spell_stat: the top of the panel « Sorts »; fighter_stat: the quick sheet of the game master beside the box (a bonus
# field with passive_base shows its passive score there: 10 + the bonus); story_card: the card of a player at the
# bottom of the room, between the gold box and the hit points (decision of Anthony, 6 December: the save DCs);
# roll_difficulty: a difficulty offered in « Demander un jet » (the save DCs). In the order of the fields of the
# template
module GameRoomPlaces
  ALL = %w[defense subtitle quick_stat spell_stat fighter_stat story_card roll_difficulty].freeze
  SINGLE = %w[defense].freeze

  def self.fields(fields, place)
    fields.select { |field| Array(field["game_room"]).include?(place) }
  end

  def self.field(fields, place)
    fields(fields, place).first
  end
end
