# What the window of the details of an item of the inventory shows (decision of 28 November): its description, then
# its curse (Cursable) and its persona (Sentient), to the player only once the game master reveals or shows them, to
# the game master always, with where they stand
module InventoryItemDetailsHelper
  # The details of the item, for the player or for the game master (game_master: true)
  def inventory_item_details(item, game_master: false)
    curse = item.curse_text if game_master || item.curse_known_to_player?
    sentience = item.sentience if game_master ? item.sentient? : item.sentience_shown_to_player?
    return if item.description.blank? && curse.nil? && sentience.nil?

    render "character_sheets/summary/item_details", item: item, curse: curse, sentience: sentience,
                                                    game_master: game_master
  end

  # « Intelligence 14 (+2) », with the modifier of the ability field of the template
  def sentient_ability_lines(item, sentience)
    fields = item.character.game_table.character_sheet_fields.index_by { |field| field["key"] }
    sentience["abilities"].to_h.filter_map do |key, score|
      field = fields[key]
      next unless field

      modifier = ModifierRules.modifier(score, field["modifier"])
      [field["label"], modifier ? "#{score} (#{format_bonus(modifier)})" : score.to_s]
    end
  end

  # « Communication : Parole », with the help of its entry when the template gives one
  def sentient_trait_lines(item, sentience)
    declaration = item.character.game_table.sentient_items.to_h
    Array(declaration["traits"]).filter_map do |trait|
      label = sentience["traits"].to_h[trait["key"]]
      next unless label

      entry = trait["entries"].find { |candidate| candidate["label"] == label }
      [trait["label"], label, entry&.dig("help")]
    end
  end

  # Where the curse stands, for the game master: hidden from the player, revealed, or lifted
  def curse_state_text(item)
    state = if item.curse_lifted then :lifted
            elsif item.curse_revealed then :revealed
            else :hidden
            end
    t("character_sheets.summary.item_details.curse_#{state}")
  end
end
