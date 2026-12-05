# The damage types a character is immune, resistant or vulnerable to (decision of Anthony, 5 December: « calculées +
# à la main »): those ticked on its sheet by hand (its fields marked damage_defense), and those granted by the options
# picked in its lists (its species, its lineage: the effect damage_defenses, ChoiceEffects::GrantedDefenses) and by
# its magic items once active (attuned when they require it: the item fields marked damage_defense), and by its
# stance while it lasts (the rage, CharacterStances). An item taken away, an attunement or a stance ended, take theirs
# away by themselves: nothing granted is written on the sheet
module CharacterDamageDefenses
  extend ActiveSupport::Concern

  def damage_defenses
    DamageDefenses.new(sheet_fields, sheet.to_h, granted_damage_defenses)
  end

  # By kind, every type it has, ticked or granted, each once (game_rooms/vitals/_damage_defenses)
  def all_damage_defenses
    damage_defenses.types_by_kind.transform_values(&:uniq)
  end

  # The fields of its sheet ticked by hand, one for each kind its template lists
  def damage_defense_fields
    sheet_fields.select { |field| field["damage_defense"] }
  end

  # Ticked by the game master in the window « Défenses » (CharacterDamageDefensesController): only the options of
  # each field, each once; an empty list removes the value. Not saved here
  def tick_damage_defenses(ticked_by_key)
    ticked = damage_defense_fields.to_h do |field|
      [field["key"], Array(ticked_by_key.to_h[field["key"]]).map(&:to_s) & field["options"].to_a]
    end
    self.sheet = sheet.to_h.merge(ticked).reject { |key, value| ticked.key?(key) && value.empty? }
  end

  # By kind of DamageDefenses::KINDS, the types granted, each once
  def granted_damage_defenses
    sources = picked_damage_defenses + item_damage_defenses + [active_stance&.dig("damage_defenses")].compact
    DamageDefenses::KINDS.index_with { |kind| sources.flat_map { |source| Array(source[kind]) }.uniq }
  end

  private

  def picked_damage_defenses
    sheet_fields.filter_map do |field|
      field.dig("effects", sheet.to_h[field["key"]].to_s, ChoiceEffects::GrantedDefenses::KEY)
    end
  end

  def item_damage_defenses
    fields = game_table.current_template_fields("item_fields").to_a.select { |field| field["damage_defense"] }
    return [] if fields.empty?

    inventory_items.select(&:magic_active?).map do |item|
      fields.to_h { |field| [field["damage_defense"], item.properties[field["key"]]] }
    end
  end
end
