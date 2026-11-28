# What the game master changes on a magic item a character carries (decision of 28 November, SRD 5.2.1): its curse,
# hidden from the player until revealed, then lifted (Remove Curse); and a persona that makes it sentient (its
# Intelligence, Wisdom, Charisma and traits), shown to the player when the game master says so
class AddCurseAndSentienceToInventoryItems < ActiveRecord::Migration[8.1]
  def change
    add_column :inventory_items, :curse_revealed, :boolean, default: false, null: false
    add_column :inventory_items, :curse_lifted, :boolean, default: false, null: false
    add_column :inventory_items, :sentience, :jsonb
  end
end
