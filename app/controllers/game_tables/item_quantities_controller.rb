# The game master changes how many of an item a player's character carries, one more or one fewer between − and +, from
# the tab « Inventaire » of the window of that character (decision of Anthony, 6 December: « modifier les quantités sur
# la fiche d'un joueur »), never under one: the whole item is taken away apart (GameTables::ItemRemovalsController).
# Any item, its starting equipment too. See ItemOfPlayersCharacter for the checks and the way back to the window
module GameTables
  class ItemQuantitiesController < ApplicationController
    include ItemOfPlayersCharacter
    include SharesCharacterChanges

    def update
      @inventory_item.change_quantity(params[:delta].to_i.clamp(-1, 1))
      share_and_go_back
    end
  end
end
