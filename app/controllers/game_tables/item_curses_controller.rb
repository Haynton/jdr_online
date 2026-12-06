# The game master reveals the curse of a magic item a player carries (update: the player now reads it, as when the
# Identify spell is cast on it), or lifts it (destroy: Remove Curse; the item no longer holds its bearer). See Cursable
module GameTables
  class ItemCursesController < ApplicationController
    include ItemOfPlayersCharacter

    before_action :require_curse

    def update
      @inventory_item.reveal_curse
      answer_on_the_sheet
    end

    def destroy
      @inventory_item.lift_curse
      answer_on_the_sheet
    end

    private

    def require_curse
      raise ActiveRecord::RecordNotFound unless @inventory_item.cursed?
    end
  end
end
