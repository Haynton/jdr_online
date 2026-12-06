# The game master moves an item of a player's character to the character of another player, or to an NPC, an enemy or a
# companion still standing (decision of Anthony, 6 December: « le MJ doit pouvoir transférer l'objet d'un joueur à un
# autre joueur », « à un PNJ, ennemi aussi »), from the tab « Inventaire » of the sheet of that character, as many as
# chosen (game_rooms/_item_handover_dialog). Even one a curse holds: the game master decides. Who may
# (ItemOfPlayersCharacter), the receiver, the feed, the room of the receiver (HandsItemsOver); back to the sheet of the
# giver
module GameTables
  class ItemTransfersController < ApplicationController
    include ItemOfPlayersCharacter
    include SharesCharacterChanges
    include HandsItemsOver

    def create
      @participation = @character.participation
      hand_over(@inventory_item, :item_transferred)
      share_and_go_back
    end

    private

    # Any character of the table: a player's, or a creature
    def item_receivers
      @game_table.characters
    end
  end
end
