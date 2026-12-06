# The game master acts on an item a character of one of its players carries (its curse, its persona), from the sheet
# of that character in the game room. Checked by the server: the game master of the table (TableOfGameMaster), and an
# item of a player's character of that table; anything else is a 404. Done, its tab « Inventaire » drawn again in place
# (morphing: its scroll and an open window kept), and the player's inventory sent again (InventorySender)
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

  # From a page of its own in the window (the persona of an item): the sheet again, on its tab « Inventaire »
  def back_to_the_sheet
    InventorySender.new(@character).to_its_player
    redirect_to sheet_on_its_inventory, status: :see_other
  end

  # From the tab « Inventaire » itself: that tab alone, the window left where it was
  def answer_on_the_sheet
    InventorySender.new(@character).to_its_player
    respond_to do |format|
      format.turbo_stream { render turbo_stream: inventory_tab_again }
      format.html { redirect_to sheet_on_its_inventory, status: :see_other }
    end
  end

  def sheet_on_its_inventory
    game_table_character_sheet_path(@game_table, @character, tab: "inventory")
  end

  def inventory_tab_again
    game_room = GameRoom.new(@game_table.participations.game_master.find_by!(user: current_user))
    turbo_stream.update(helpers.character_window_panel_id("inventory"),
                        method: :morph, partial: GameTables::CharacterWindowTabsHelper::TAB_PARTIALS.fetch("inventory"),
                        locals: { character: @character, game_room: })
  end

  # What the item changed (its armour class, its attacks, the weight carried) goes to the whole table first
  def share_and_answer
    share_the_new_values(@character.reload)
    answer_on_the_sheet
  end
end
