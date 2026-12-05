require "test_helper"

# A weapon of the game given to a creature from the tab « Fiche » of its window (GameTables::NpcsController#give_weapon,
# Catalogs::WeaponGivenToCreature): the form saved, its attack worked out from its sheet as the template says
# (CharacterSheets::CreatureWeaponAttack), the weapon in its inventory, the form back with the window kept open
class CreatureWeaponGiftTest < ActionDispatch::IntegrationTest
  NPC_FIELDS = { "fields" => [
    { "key" => "challenge", "label" => "FP", "type" => "choice", "options" => %w[0 1/4 5], "section" => "Identité" },
    { "key" => "strength", "label" => "Force", "type" => "ability", "modifier" => "half_above_ten",
      "section" => "Caractéristiques" },
    { "key" => "dexterity", "label" => "Dextérité", "type" => "ability", "modifier" => "half_above_ten",
      "section" => "Caractéristiques" },
    { "key" => "attacks", "label" => "Attaques", "type" => "attacks", "section" => "Combat" }
  ] }.freeze
  WEAPON_ATTACKS = { "melee_ability" => "strength", "ranged_ability" => "dexterity", "proficiency_from" => "challenge",
                     "proficiency_by_rating" => { "0" => 2, "1/4" => 2, "5" => 3 } }.freeze
  WEAPON_FIELDS = %w[weapon_kind damage_dice damage_type].map do |key|
    { "key" => key, "label" => key, "type" => "text", "short" => true }
  end + [{ "key" => "finesse", "label" => "Finesse", "type" => "boolean" },
         { "key" => "ranged", "label" => "À distance", "type" => "boolean" },
         { "key" => "range_normal", "label" => "Portée", "type" => "number" },
         { "key" => "range_long", "label" => "Portée longue", "type" => "number" }]

  GRID = { "cell_length" => 1.5, "unit" => "m" }.freeze
  SHEET = { "challenge" => "5", "strength" => "16", "dexterity" => "12" }.freeze

  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(npc_fields: NPC_FIELDS,
                           character_fields: sheet_template.character_fields.merge(
                             "creature_weapon_attacks" => WEAPON_ATTACKS, "grid" => GRID
                           ),
                           item_fields: { "fields" => sheet_template.item_fields["fields"] + WEAPON_FIELDS })
    create_weapon(sheet_template, "rusty-dagger", "Dague rouillée", "damage_dice" => "1d4", "finesse" => true)
    create_weapon(sheet_template, "yew-longbow", "Arc en if",
                  "damage_dice" => "1d8", "ranged" => true, "range_normal" => 45, "range_long" => 180)
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @bandit = @game_table.characters.create!(kind: :monster, name: "Bandit",
                                             sheet: { "challenge" => "5", "strength" => 16, "dexterity" => 12 })
    sign_in @game_master
  end

  test "a dagger: the better of strength and dexterity, the bonus of its rating, then one more in its inventory" do
    give("rusty-dagger", sheet: SHEET)

    assert_redirected_to edit_game_table_npc_path(@game_table, @bandit, tab: "sheet", weapon_given: 1)
    attack = @bandit.reload.sheet["attacks"].sole
    assert_equal({ "name" => "Dague rouillée", "to_hit" => 6, "damage" => "1d4+3", "reach" => 1.5,
                   "range" => "Allonge 1,5 m" }, attack)
    assert_equal [["Dague rouillée", 1]], @bandit.inventory_items.pluck(:name, :quantity)

    give("rusty-dagger", sheet: SHEET)
    assert_equal [["Dague rouillée", 2]], @bandit.inventory_items.reload.pluck(:name, :quantity)
  end

  test "a long bow: dexterity, its range; the values typed in the form are saved first" do
    give("yew-longbow", npc: { name: "Bandit masqué" }, sheet: SHEET.merge("challenge" => "0", "dexterity" => "14"))

    @bandit.reload
    assert_equal "Bandit masqué", @bandit.name
    assert_equal({ "name" => "Arc en if", "to_hit" => 4, "damage" => "1d8+2", "range_normal" => 45, "range_long" => 180,
                   "range" => "Portée 45/180 m" }, @bandit.sheet["attacks"].sole)
  end

  test "the list of the weapons is in the form of a creature saved, the window kept open by its button" do
    get edit_game_table_npc_path(@game_table, @bandit), headers: { "Turbo-Frame" => "npc_dialog" }

    assert_select "select[name=weapon_key] option[value=rusty-dagger]", text: "Dague rouillée"
    assert_select "button[name=give_weapon][data-keeps-dialog-open]"
    get edit_game_table_npc_path(@game_table, @bandit, weapon_given: 1), headers: { "Turbo-Frame" => "npc_dialog" }
    assert_select "select[name=weapon_key][autofocus]"
  end

  test "a weapon the table does not offer is a 404, nothing saved" do
    give("unknown-weapon", sheet: { "challenge" => "5" })

    assert_response :not_found
    assert_empty @bandit.reload.inventory_items
  end

  private

  def give(weapon_key, sheet:, npc: {})
    patch game_table_npc_path(@game_table, @bandit),
          params: { npc: { name: @bandit.name, kind: "monster", sheet: }.merge(npc), weapon_key:, give_weapon: "1" },
          headers: { "Turbo-Frame" => "npc_dialog" }
  end

  def create_weapon(sheet_template, key, name, properties)
    sheet_template.catalog_entries.create!(kind: "item", key:, name:,
                                           properties: { "category" => "Arme", "weapon_kind" => key }.merge(properties))
  end
end
