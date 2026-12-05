require "test_helper"

# A creature copied from the bestiary gets the weapons of its attacks in its inventory: the items of the table named
# like its attacks, weapons only, one of each
class CreatureWeaponsTest < ActiveSupport::TestCase
  NPC_FIELDS = { "fields" => [
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
      "section" => "Combat" },
    { "key" => "attacks", "label" => "Attaques", "type" => "attacks", "section" => "Combat" }
  ] }.freeze
  GOBLIN_ATTACKS = [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" },
                    { "name" => "Arc court (forme humanoïde)", "to_hit" => 4, "damage" => "1d6+2 perforants" },
                    { "name" => "Morsure", "to_hit" => 4, "damage" => "1d4" },
                    { "name" => "Chaîne", "to_hit" => 4, "damage" => "1d6" }].freeze

  setup do
    @sheet_template = EquipmentSpellsTemplateBuilder.create_template
    weapon_kind = { "key" => "weapon_kind", "label" => "Type d'arme", "type" => "text", "short" => true }
    @sheet_template.update!(npc_fields: NPC_FIELDS,
                            item_fields: { "fields" => @sheet_template.item_fields["fields"] + [weapon_kind] })
    @game_table = GameTable.create!(name: "La Crypte", sheet_template: @sheet_template,
                                    template_snapshot: @sheet_template.snapshot)
    create_item("scimitar", "Cimeterre", "weapon_kind" => "scimitars")
    create_item("shortbow", "Arc court", "weapon_kind" => "shortbows")
    create_item("chain", "Chaîne", {})
    @sheet_template.catalog_entries.create!(kind: "monster", key: "goblin", name: "Gobelin",
                                            properties: { "hp" => { "current" => 7, "max" => 7 },
                                                          "attacks" => GOBLIN_ATTACKS })
  end

  test "each goblin copied from the bestiary carries its scimitar and its short bow, not a chain" do
    goblins = Catalogs::CreatureCopier.new(@game_table).call("goblin", quantity: 2)

    goblins.each do |goblin|
      assert_equal ["Arc court", "Cimeterre"], goblin.inventory_items.order(:name).pluck(:name)
      assert_equal [1, 1], goblin.inventory_items.pluck(:quantity)
    end
  end

  test "a weapon the table turned off is not given" do
    @game_table.update!(disabled_catalog_keys: { "item" => ["scimitar"] })

    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin").first

    assert_equal ["Arc court"], goblin.inventory_items.pluck(:name)
  end

  test "given again (the creatures copied before), a weapon it already carries is not given twice" do
    goblin = Catalogs::CreatureCopier.new(@game_table).call("goblin").first

    Catalogs::CreatureWeapons.new(@game_table).call(goblin.reload)

    assert_equal ["Arc court", "Cimeterre"], goblin.inventory_items.order(:name).pluck(:name)
  end

  private

  def create_item(key, name, properties)
    @sheet_template.catalog_entries.create!(kind: "item", key: key, name: name,
                                            properties: { "category" => "Arme" }.merge(properties))
  end
end
