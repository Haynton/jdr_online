# What a player's character received goes to the table by parts (its values, SharesCharacterChanges) and to its
# player (their inventory, InventorySender): never by loading their room again, which closed what they had open
module ShowsAGift
  extend ActiveSupport::Concern

  included do
    include SharesCharacterChanges
  end

  private

  def show_the_gift(character)
    return unless character.pc?

    share_the_new_values(character.reload)
    InventorySender.new(character).to_its_player
  end
end
