require "test_helper"
require "turbo/broadcastable/test_helper"

# What the game master changes in the inventory of a player's character from the tab « Inventaire » of its window
# (decision of Anthony, 6 December): how many of an item, between − and +, and the whole item taken away, its starting
# equipment too, equipped, attuned or cursed. Anyone else gets a 404
class GameMasterPlayerItemsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    %w[items magic].each do |kind|
      Catalogs::Loader.new(Rails.root.join("db/seeds/catalogs/heroic_fantasy_#{kind}.fr.json")).call
    end
    @game_table = GameTable.new(name: "La Crypte", starting_level: 1, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @game_master = User.create!(email: "gm@example.com", username: "meneuse", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Brune",
                                                 sheet: { "class" => "Guerrier", "level" => 1, "strength" => 16 })
  end

  test "the window shows − and + and a bin for each item, to the game master" do
    shield = give("shield-of-missile-attraction")
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character, tab: "inventory"),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }

    assert_select "form[action=?] input[name=delta][value='1']",
                  game_table_inventory_item_quantity_path(@game_table, shield)
    assert_select "form[action=?][data-turbo-confirm*=?]", game_table_inventory_item_removal_path(@game_table, shield),
                  "Brune"
  end

  test "the game master changes how many, never under one, shared with the table" do
    bolts = give("bolts", quantity: 2)
    sign_in @game_master

    assert_turbo_stream_broadcasts @game_table do
      patch game_table_inventory_item_quantity_path(@game_table, bolts), params: { delta: 1 }
    end
    assert_redirected_to game_table_character_sheet_path(@game_table, @character, tab: "inventory")
    assert_equal 3, bolts.reload.quantity

    3.times { patch game_table_inventory_item_quantity_path(@game_table, bolts), params: { delta: -5 } }
    assert_equal 1, bolts.reload.quantity
  end

  test "from the window, only the tab « Inventaire » comes back, morphed in place: the window keeps its scroll" do
    bolts = give("bolts", quantity: 2)
    sign_in @game_master

    patch game_table_inventory_item_quantity_path(@game_table, bolts), params: { delta: 1 }, as: :turbo_stream

    assert_response :ok
    assert_select "turbo-stream[action=update][target=character-window-panel-inventory][method=morph]" \
                  " template form[action=?]", game_table_inventory_item_quantity_path(@game_table, bolts)
    assert_equal 3, bolts.reload.quantity
  end

  test "the game master takes away any item, a cursed one attuned and worn included" do
    axe = give("berserker-axe")
    axe.update!(equipped: true, attuned: true)
    sign_in @game_master

    assert_turbo_stream_broadcasts @game_table do
      post game_table_inventory_item_removal_path(@game_table, axe)
    end
    assert_redirected_to game_table_character_sheet_path(@game_table, @character, tab: "inventory")
    assert_not InventoryItem.exists?(axe.id)
  end

  test "the game master equips an armour or takes it off, another armour taken off" do
    leather = @character.inventory_items.create!(key: "leather-armor", name: "Armure de cuir", equipped: true,
                                                 properties: { "armor_base" => 11 })
    chain_mail = @character.inventory_items.create!(key: "chain-mail", name: "Cotte de mailles",
                                                    properties: { "armor_base" => 16, "armor_dexterity_cap" => 0 })
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character, tab: "inventory"),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "form[action=?] input[type=checkbox][name=equipped]",
                  game_table_inventory_item_equipment_path(@game_table, chain_mail)

    assert_turbo_stream_broadcasts @game_table do
      patch game_table_inventory_item_equipment_path(@game_table, chain_mail), params: { equipped: "1" }
    end
    assert_redirected_to game_table_character_sheet_path(@game_table, @character, tab: "inventory")
    assert [chain_mail.reload.equipped, !leather.reload.equipped].all?

    patch game_table_inventory_item_equipment_path(@game_table, chain_mail), params: { equipped: "0" }
    assert_not chain_mail.reload.equipped
  end

  test "a player changes neither how many nor what their character carries this way" do
    bolts = give("bolts", quantity: 2)
    sign_in @player

    patch game_table_inventory_item_quantity_path(@game_table, bolts), params: { delta: 1 }
    assert_response :not_found
    sign_in @player
    post game_table_inventory_item_removal_path(@game_table, bolts)
    assert_response :not_found
    sign_in @player
    patch game_table_inventory_item_equipment_path(@game_table, bolts), params: { equipped: "1" }
    assert_response :not_found
    assert_equal 2, bolts.reload.quantity
  end

  private

  def give(key, quantity: 1)
    entry = Catalogs::TableCatalog.new(@game_table).entries("item").find_by!(key: key)
    @character.inventory_items.create!(InventoryItem.from_entry(entry, quantity: quantity).attributes.compact)
  end
end
