# What a player chooses for their own play, common to every game (the spells kept at hand, decision of Anthony,
# 8 December): never game state, so outside the lock and the feed
class AddPlayPreferencesToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :play_preferences, :jsonb, null: false, default: {}
  end
end
