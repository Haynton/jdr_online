module DiceRolls
  # What a roll keeps in the feed for its animation in the game room (game_rooms/_dice_roll_animation): besides the
  # dice and the total, the kind of die, the dice kept (the best or the worst one with a mode, advantage) and the
  # bonus, so the big die stops on the face the server rolled, never on one drawn by the browser
  module Animation
    def self.params(result)
      { dice: result.dice, total: result.total, sides: result.sides, kept: result.kept, bonus: result.bonus }
    end
  end
end
