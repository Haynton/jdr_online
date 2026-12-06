# The damage of a rage and Great Weapon Fighting (Anthony's bug 12 of 6 December): the templates and the copies of the
# tables made before get the bonus of the stance rage to the attacks of Strength (weapon_damage_bonus), the effect of
# the style great_weapon_fighting (a 1 or a 2 counts 3) and the field two_handed of the items, before ranged; the
# weapons held with two hands of the catalogues and of the inventories are marked so. A part that already declares
# them is left as it is
class GiveRageDamageAndGreatWeaponFighting < ActiveRecord::Migration[8.1]
  # Plain records, so that the migration does not depend on the models of today
  class TemplateRecord < ApplicationRecord
    self.table_name = "sheet_templates"
  end

  class TableRecord < ApplicationRecord
    self.table_name = "game_tables"
  end

  RAGE_BONUS = { "ability" => "strength", "by_level" => ([2] * 8) + ([3] * 7) + ([4] * 5) }.freeze
  STYLE_EFFECTS = { "two_handed_damage_die_minimum" => 3 }.freeze
  # The new help of the rage, by its help of before
  RAGE_HELPS = {
    "Une action bonus et un usage de Rage : résistance aux dégâts contondants, perforants et tranchants tant " \
    "qu'elle dure." => "Une action bonus et un usage de Rage : résistance aux dégâts contondants, perforants et " \
                       "tranchants tant qu'elle dure, et un bonus aux dégâts des attaques de Force (+2, +3 au " \
                       "niveau 9, +4 au niveau 16).",
    "A bonus action and one use of Rage: resistance to bludgeoning, piercing and slashing damage while it " \
    "lasts." => "A bonus action and one use of Rage: resistance to bludgeoning, piercing and slashing damage while " \
                "it lasts, and a bonus to the damage of Strength attacks (+2, +3 at level 9, +4 at level 16)."
  }.freeze
  # The field two_handed in the language of the field ranged it follows
  TWO_HANDED_FIELDS = {
    "À distance" => { "key" => "two_handed", "label" => "À deux mains", "section" => "Arme",
                      "shown_with" => { "field" => "category", "values" => ["Arme"] }, "type" => "boolean",
                      "help" => "Elle se tient à deux mains : le style Combat avec une arme à deux mains " \
                                "s'applique à ses dégâts." },
    "Ranged" => { "key" => "two_handed", "label" => "Two-Handed", "section" => "Weapon",
                  "shown_with" => { "field" => "category", "values" => ["Weapon"] }, "type" => "boolean",
                  "help" => "It is held with two hands: the Great Weapon Fighting style applies to its damage." }
  }.freeze
  TWO_HANDED_KINDS = %w[glaives greataxes greatclubs greatswords halberds heavy-crossbows lances light-crossbows
                        longbows mauls muskets pikes shortbows].freeze
  ITEM_TABLES = %w[catalog_entries inventory_items].freeze

  def up
    change_everywhere(adding: true)
    ITEM_TABLES.each do |table|
      execute <<~SQL.squish
        UPDATE #{table} SET properties = properties || '{"two_handed": true}'::jsonb
        WHERE properties->>'weapon_kind' IN (#{kinds_list}) AND NOT properties ? 'two_handed'
      SQL
    end
  end

  def down
    change_everywhere(adding: false)
    ITEM_TABLES.each do |table|
      execute "UPDATE #{table} SET properties = properties - 'two_handed' " \
              "WHERE properties->>'weapon_kind' IN (#{kinds_list})"
    end
  end

  private

  def kinds_list
    TWO_HANDED_KINDS.map { |kind| connection.quote(kind) }.join(", ")
  end

  def change_everywhere(adding:)
    TemplateRecord.find_each do |template|
      template.update_columns(character_fields: character_fields_for(template.character_fields, adding:),
                              item_fields: item_fields_for(template.item_fields, adding:))
    end
    TableRecord.where.not(template_snapshot: nil).find_each do |game_table|
      game_table.update_columns(template_snapshot: snapshot_for(game_table.template_snapshot, adding:))
    end
  end

  def snapshot_for(snapshot, adding:)
    copy = snapshot.to_h
    copy["character_fields"] &&= character_fields_for(copy["character_fields"], adding:)
    copy["item_fields"] &&= item_fields_for(copy["item_fields"], adding:)
    copy
  end

  def character_fields_for(character_fields, adding:)
    return character_fields unless character_fields.is_a?(Hash)

    changed = changed_list(character_fields, "stances") { |stance| stance_for(stance, adding:) }
    changed_list(changed, "fighting_styles") { |style| style_for(style, adding:) }
  end

  def changed_list(character_fields, key, &)
    list = character_fields[key]
    return character_fields unless list.is_a?(Array) && list.all?(Hash)

    character_fields.merge(key => list.map(&))
  end

  def stance_for(stance, adding:)
    return stance unless stance["key"] == "rage"
    return stance_without_bonus(stance) unless adding
    return stance if stance.key?("weapon_damage_bonus")

    stance.merge("weapon_damage_bonus" => RAGE_BONUS, "help" => RAGE_HELPS.fetch(stance["help"], stance["help"]))
  end

  def stance_without_bonus(stance)
    stance.except("weapon_damage_bonus").merge("help" => RAGE_HELPS.key(stance["help"]) || stance["help"])
  end

  def style_for(style, adding:)
    return style unless style["key"] == "great_weapon_fighting"
    return style.except("effects") unless adding

    style.key?("effects") ? style : style.merge("effects" => STYLE_EFFECTS)
  end

  def item_fields_for(item_fields, adding:)
    fields = item_fields.to_h["fields"]
    return item_fields unless fields.is_a?(Array)
    return item_fields.merge("fields" => fields.reject { |field| field["key"] == "two_handed" }) unless adding
    return item_fields if fields.any? { |field| field["key"] == "two_handed" }

    item_fields.merge("fields" => fields.flat_map { |field| with_two_handed_before(field) })
  end

  def with_two_handed_before(field)
    two_handed = TWO_HANDED_FIELDS[field["label"]] if field["key"] == "ranged"
    two_handed ? [two_handed, field] : [field]
  end
end
