# A magic item made sentient by the game master (decision of 28 November, SRD 5.2.1): its persona, kept with it
# (sentience: { "abilities" => { "intelligence" => 14, ... }, "traits" => { "alignment" => "Chaotique bon", ... },
# "notes" => "...", "shown" => true }), its abilities and the tables of its traits declared by the template
# (character_fields.sentient_items). The player reads it once the game master shows it. Part of InventoryItem
module Sentient
  extend ActiveSupport::Concern

  def sentient?
    sentience.present?
  end

  def sentience_shown_to_player?
    sentient? && sentience["shown"] == true
  end

  # Whether the template lets it become sentient: a magic item (it has a rarity), never a potion nor a scroll
  # (excluded_categories)
  def may_become_sentient?
    declaration = character.game_table.sentient_items
    return false unless declaration

    properties["rarity"].present? && Array(declaration["excluded_categories"]).exclude?(properties["category"])
  end
end
