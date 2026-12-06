# The game master acts on an item a character of one of its players carries (its curse, its persona), from the sheet
# of that character in the game room. Checked by the server: the game master of the table (TableOfGameMaster), and an
# item of a player's character of that table; anything else is a 404. Done, back to the sheet (in its window, on its
# tab « Inventaire »), and the player's room refreshed: their inventory shows the change
module ItemOfPlayersCharacter
  extend ActiveSupport::Concern

  included do
    include TableOfGameMaster

    before_action :set_item_of_players_character
  end

  private

  def set_item_of_players_character
    @inventory_item = InventoryItem.joins(:character).merge(@game_table.characters.pc).find(params[:inventory_item_id])
    @character = @inventory_item.character
  end

  def back_to_the_sheet
    Turbo::StreamsChannel.broadcast_refresh_to(@game_table, @character.participation)
    redirect_to game_table_character_sheet_path(@game_table, @character, tab: "inventory"), status: :see_other
  end

  # What the item changed (its armour class, its attacks, the weight carried) goes to the whole table first
  # (SharesCharacterChanges, which reads the participation of the character)
  def share_and_go_back
    @participation = @character.participation
    share_the_new_values(@character.reload)
    back_to_the_sheet
  end
end
