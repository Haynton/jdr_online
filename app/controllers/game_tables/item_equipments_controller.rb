# The game master equips an armour, a shield or a weapon a player's character carries, or takes it off, from the tab
# « Inventaire » of the window of that character (decision of Anthony, 6 December: « équiper, déséquiper un
# équipement »), with the switch of the player (game_rooms/panels/_equip_switch): another armour or shield is taken
# off (Equippable). A cursed item too: the game master decides. Its armour class and its attacks are worked out again.
# See ItemOfPlayersCharacter for the checks and the way back to the window
module GameTables
  class ItemEquipmentsController < ApplicationController
    include ItemOfPlayersCharacter
    include SharesCharacterChanges

    def update
      raise ActiveRecord::RecordNotFound unless @inventory_item.equippable?

      @inventory_item.equip(params[:equipped] == "1")
      share_and_go_back
    end
  end
end
