require "test_helper"

# What an NPC or an enemy carries, in its window over the game room (GameTables::NpcInventoryItemsController): the items
# the game master gave it, one taken out at a time; the game master of the table only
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

  test "the window of the goblin lists what it carries, each with its « −1 », the last one asked first" do
    @goblin.inventory_items.create!(name: "Corde", quantity: 1)
    sign_in @game_master

    get game_table_npc_inventory_items_path(@game_table, @goblin), headers: { "Turbo-Frame" => "npc_dialog" }

    assert_response :ok
    assert_select "turbo-frame#npc_dialog h2", text: "Gobelin"
    assert_select "form[data-keeps-dialog-open][action=?]:not([data-turbo-confirm])",
                  game_table_npc_inventory_item_path(@game_table, @goblin, @dagger)
    assert_select "form[data-keeps-dialog-open][data-turbo-confirm*=Corde]"
  end

  test "« −1 » takes one out, then the last one away" do
    sign_in @game_master

    delete game_table_npc_inventory_item_path(@game_table, @goblin, @dagger)
    assert_redirected_to game_table_npc_inventory_items_path(@game_table, @goblin)
    assert_equal 1, @dagger.reload.quantity

    delete game_table_npc_inventory_item_path(@game_table, @goblin, @dagger)
    assert_empty @goblin.inventory_items.reload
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
