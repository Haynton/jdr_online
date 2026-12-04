# The bottom of the room of a player while the turns run (decision of 4 December, mockup
# docs/prototypes/turn-actions.html): the card of the fighter whose turn it is in the middle, theirs on their turn, at
# the place of their card of the narration (game_rooms/_story_card); the fighters before it on its left, those after
# it and those out of the fight on its right
module TurnCardsHelper
  TurnStrip = Data.define(:before, :current, :after, :out_of_fight)

  # nil where the strip of the fighters stays: for the game master, while the order is set, or without a fighter
  # whose turn it is in sight
  def player_turn_strip(game_room)
    return if game_room.game_master? || !combat_running?(game_room)

    in_fight, out_of_fight = combat_order_parts(game_room)
    index = in_fight.index { |group| combat_current?(game_room, group) }
    return unless index

    TurnStrip.new(before: in_fight.first(index), current: in_fight[index], after: in_fight.drop(index + 1),
                  out_of_fight:)
  end

  # The card in the middle stands for the place of its fighter in the order: the same marks as a place of the strip
  # (game_rooms/_combat_place), and the one of the fighter whose turn it is
  def turn_card_place_data(group)
    { group_key: group.key, side: group.side, token_id: combat_place_token_id(group), current: "" }
  end
end
