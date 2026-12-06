# The game master takes a whole item out of the inventory of a player's character, asked first, from the tab
# « Inventaire » of the window of that character (decision of Anthony, 6 December: « supprimer un objet, même ceux de
# l'équipement de départ »): equipped, attuned or cursed, the game master decides. Its armour class and its attacks
# are worked out again. See ItemOfPlayersCharacter for the checks and the way back to the window
module GameTables
  class ItemRemovalsController < ApplicationController
    include ItemOfPlayersCharacter
    include SharesCharacterChanges

    def create
      @inventory_item.destroy
      share_and_go_back
    end
  end
end
