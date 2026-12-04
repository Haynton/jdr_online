# « Prendre en main » or « Ranger » a weapon from the window « Inventaire » of the card of a player's turn (decision of
# 4 December: the Interaction of the turn, TurnItems::WeaponSwap); the same window and the same answer as using an
# item (its views are those of ItemUsesController, which it inherits)
module GameTables
  module BoardTokens
    class WeaponSwapsController < ItemUsesController
      private

      def service = TurnItems::WeaponSwap
    end
  end
end
