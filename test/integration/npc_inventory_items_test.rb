require "test_helper"

# What an NPC or an enemy carries, in its window over the game room (GameTables::NpcInventoryItemsController): the items
# the game master gave it, one more or one fewer, or taken away (asked first); the game master of the table only
class NpcInventoryItemsTest < ActionDispatch::IntegrationTest
  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @dagger = @goblin.inventory_items.create!(name: "Dague", quantity: 2)
  end

  test "the window of the goblin lists what it carries, how many between − and +, and a bin asked first" do
    rope = @goblin.inventory_items.create!(name: "Corde", quantity: 1)
    sign_in @game_master

    get game_table_npc_inventory_items_path(@game_table, @goblin), headers: { "Turbo-Frame" => "npc_dialog" }

    assert_response :ok
    assert_select "turbo-frame#npc_dialog h2", text: "Gobelin"
    assert_select "turbo-frame[data-keeps-dialog-open]#npc_inventory_#{@goblin.id}"
    rope_path = game_table_npc_inventory_item_path(@game_table, @goblin, rope)
    assert_select "form[action=?] button[disabled][aria-label*=Retirer]", rope_path
    assert_select "form[action=?] button:not([disabled])[aria-label*=Retirer]",
                  game_table_npc_inventory_item_path(@game_table, @goblin, @dagger)
    assert_select "form[action=?][data-turbo-confirm*=Corde] input[name=_method][value=delete]", rope_path
  end

  test "− and + change how many it carries, never under one; the bin takes the item away" do
    sign_in @game_master
    path = game_table_npc_inventory_item_path(@game_table, @goblin, @dagger)

    patch path, params: { delta: 1 }
    assert_redirected_to game_table_npc_inventory_items_path(@game_table, @goblin)
    assert_equal 3, @dagger.reload.quantity

    3.times { patch path, params: { delta: -1 } }
    assert_equal 1, @dagger.reload.quantity

    delete path
    assert_empty @goblin.inventory_items.reload
  end

  test "a weapon one of its attacks is named after is « En main », another item is not" do
    attacks_field = { "key" => "attacks", "label" => "Attaques", "type" => "attacks", "section" => "Combat" }
    @game_table.sheet_template.update!(npc_fields: { "fields" => [attacks_field] })
    @goblin.update!(sheet: { "attacks" => [{ "name" => "Dague", "to_hit" => 4, "damage" => "1d4+2" }] })
    @dagger.update!(properties: { "damage_dice" => "1d4" })
    @goblin.inventory_items.create!(name: "Corde", quantity: 1)
    sign_in @game_master

    get game_table_npc_inventory_items_path(@game_table, @goblin), headers: { "Turbo-Frame" => "npc_dialog" }

    assert_select "li", text: /Dague.*En main/m
    assert_select "li", text: /Corde/ do |rope|
      assert_no_match(/En main/, rope.text)
    end
  end

  test "a player cannot open it, nor the inventory of a player's character be reached this way" do
    sign_in @player
    get game_table_npc_inventory_items_path(@game_table, @goblin)
    assert_response :not_found

    aria = @game_table.participations.find_by(user: @player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    sign_in @game_master
    get game_table_npc_inventory_items_path(@game_table, aria)
    assert_response :not_found
  end
end
