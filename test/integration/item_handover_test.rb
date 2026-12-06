require "test_helper"

# An item handed from a player's character to another character (ItemTransfer; decision of Anthony, 6 December): by
# its player (GameTables::OwnItemGiftsController) within reach (HandOverReach), never one a curse holds; by the game
# master (GameTables::ItemTransfersController), even then. As many as chosen, arriving taken off and not attuned, in
# the feed
class ItemHandoverTest < ActionDispatch::IntegrationTest
  include HandOverBoard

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
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @player, @brune = player_with_character("joueur", "Brune")
    @other_player, @pip = player_with_character("autre", "Pip")
    @tokens = place_on_a_board(@brune => [1, 1], @pip => [2, 2])
  end

  test "a player gives some of a stack, the rest stays, and the feed says it" do
    arrows = give("arrows", quantity: 20)
    sign_in @player
    post game_table_inventory_item_gift_path(@game_table, arrows), params: { character_id: @pip.id, quantity: 5 },
                                                                   as: :turbo_stream
    assert_response :success
    assert_equal 15, arrows.reload.quantity
    assert_equal 5, @pip.inventory_items.find_by!(name: arrows.name).quantity
    assert_equal "item_handed_over", @game_table.chat_messages.last.event_key
  end

  test "given to someone who carries the same item, it joins their line" do
    arrows = give("arrows", quantity: 20)
    entry = Catalogs::TableCatalog.new(@game_table).entries("item").find_by!(key: "arrows")
    pips_arrows = @pip.inventory_items.create!(InventoryItem.from_entry(entry, quantity: 10).attributes.compact)
    sign_in @player

    post game_table_inventory_item_gift_path(@game_table, arrows), params: { character_id: @pip.id, quantity: 5 },
                                                                   as: :turbo_stream
    assert_equal [15, 15], [arrows.reload.quantity, pips_arrows.reload.quantity]

    post game_table_inventory_item_gift_path(@game_table, arrows), params: { character_id: @pip.id, quantity: 15 },
                                                                   as: :turbo_stream
    assert_not InventoryItem.exists?(arrows.id)
    assert_equal [30], @pip.inventory_items.where(key: "arrows").pluck(:quantity)
  end

  test "an item handed over meanwhile is refused once locked: never moved again, nor lost by the same gift twice" do
    arrows = give("arrows", quantity: 20)
    transfer = ItemTransfer.new(arrows, receiver: @pip, quantity: 20)
    InventoryItem.where(id: arrows.id).update_all(character_id: @pip.id) # the same gift sent twice, the first done

    assert_raises(ItemTransfer::HandedOverMeanwhile) { transfer.call }
    assert_equal [20], @pip.inventory_items.where(key: "arrows").pluck(:quantity)
  end

  test "the whole line moves, taken off and not attuned" do
    armor = give("leather-armor")
    armor.equip(true)
    sign_in @player
    post game_table_inventory_item_gift_path(@game_table, armor), params: { character_id: @pip.id, quantity: 9 },
                                                                  as: :turbo_stream
    armor.reload
    assert_equal @pip, armor.character
    assert_not armor.equipped
  end

  test "a player never gives what a curse holds, nor to themselves, nor someone else's item" do
    axe = give("berserker-axe")
    axe.update!(attuned: true)
    sign_in @player
    post game_table_inventory_item_gift_path(@game_table, axe), params: { character_id: @pip.id }, as: :turbo_stream
    assert_equal @brune, axe.reload.character

    dagger = give("dagger")
    post game_table_inventory_item_gift_path(@game_table, dagger), params: { character_id: @brune.id }, as: :turbo_stream
    assert_equal @brune, dagger.reload.character

    sign_in @other_player
    post game_table_inventory_item_gift_path(@game_table, dagger), params: { character_id: @pip.id }, as: :turbo_stream
    assert_response :not_found
    assert_equal @brune, dagger.reload.character
  end

  test "the game master moves any item, even one a curse holds, and a player may not" do
    axe = give("berserker-axe")
    axe.update!(attuned: true)
    sign_in @player
    post game_table_inventory_item_transfer_path(@game_table, axe), params: { character_id: @pip.id }
    assert_response :not_found

    sign_in @game_master
    post game_table_inventory_item_transfer_path(@game_table, axe), params: { character_id: @pip.id }
    assert_redirected_to game_table_character_sheet_path(@game_table, @brune, tab: "inventory")
    axe.reload
    assert_equal @pip, axe.character
    assert_not axe.attuned
    assert_equal "item_transferred", @game_table.chat_messages.last.event_key
  end

  test "a player gives within reach only: one cell around, shown, never unseen; the panel says when it is too far" do
    dagger = give("dagger")
    sign_in @player
    @tokens[@pip].update!(column: 3, row: 1)
    post game_table_inventory_item_gift_path(@game_table, dagger), params: { character_id: @pip.id }, as: :turbo_stream
    assert_select "#game-room-inventory [role=alert]", text: /n'est plus à portée/
    assert_equal @brune, dagger.reload.character

    @tokens[@pip].update!(column: 2, row: 0, hidden: true)
    post game_table_inventory_item_gift_path(@game_table, dagger), params: { character_id: @pip.id }, as: :turbo_stream
    assert_equal @brune, dagger.reload.character

    @tokens[@pip].update!(hidden: false)
    @pip.update!(conditions: ["invisible"])
    unseen = @game_table.template_snapshot.deep_dup
    unseen["character_fields"]["conditions"].find { |condition| condition["key"] == "invisible" }["unseen"] = true
    @game_table.update!(template_snapshot: unseen)
    post game_table_inventory_item_gift_path(@game_table, dagger), params: { character_id: @pip.id }, as: :turbo_stream
    assert_equal @brune, dagger.reload.character
  end

  test "a player gives an item to a creature beside them, written for the game master alone" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @game_table.board_game_map.board_tokens.create!(character: goblin, column: 0, row: 0, hidden: false)
    dagger = give("dagger")
    sign_in @player

    get game_table_hand_over_receivers_path(@game_table, kind: "item")
    assert_select "turbo-frame#hand-over-receivers-item input[name=character_id][value=?]", goblin.id.to_s
    post game_table_inventory_item_gift_path(@game_table, dagger), params: { character_id: goblin.id }, as: :turbo_stream

    assert_equal goblin, dagger.reload.character
    assert @game_table.chat_messages.last.game_master_only
  end

  test "the game master moves an item to a creature anywhere, written for the game master alone" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    dagger = give("dagger")
    sign_in @game_master
    post game_table_inventory_item_transfer_path(@game_table, dagger), params: { character_id: goblin.id }
    assert_equal goblin, dagger.reload.character
    assert @game_table.chat_messages.last.game_master_only
  end

  test "from the inventory of a creature, the game master gives to another creature or to a player" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    orc = @game_table.characters.create!(kind: :monster, name: "Orc")
    daggers = goblin.inventory_items.create!(name: "Dague", quantity: 3)
    sign_in @game_master

    get game_table_npc_inventory_items_path(@game_table, goblin), headers: { "Turbo-Frame" => "npc_dialog" }
    assert_select "button[data-item-handover-url-param=?]",
                  game_table_npc_inventory_item_transfer_path(@game_table, goblin, daggers)
    assert_select "dialog input[name=character_id][value=?]", orc.id.to_s
    assert_select "dialog input[name=character_id][value=?]", @pip.id.to_s
    assert_select "dialog input[name=character_id][value=?]", goblin.id.to_s, count: 0

    post game_table_npc_inventory_item_transfer_path(@game_table, goblin, daggers),
         params: { character_id: orc.id, quantity: 1 }
    assert_redirected_to game_table_npc_inventory_items_path(@game_table, goblin)
    assert_equal 2, daggers.reload.quantity
    assert_equal 1, orc.inventory_items.find_by!(name: "Dague").quantity
    assert @game_table.chat_messages.last.game_master_only

    post game_table_npc_inventory_item_transfer_path(@game_table, goblin, daggers),
         params: { character_id: @pip.id, quantity: 2 }
    assert_equal @pip, daggers.reload.character
    assert_not @game_table.chat_messages.last.game_master_only
  end

  test "a player never gives from a creature, nor the game master to a defeated one or to itself" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    daggers = goblin.inventory_items.create!(name: "Dague", quantity: 1)
    path = game_table_npc_inventory_item_transfer_path(@game_table, goblin, daggers)
    sign_in @player
    post path, params: { character_id: @brune.id }
    assert_response :not_found

    sign_in @game_master
    post path, params: { character_id: goblin.id }
    assert_response :not_found
    assert_equal goblin, daggers.reload.character
  end

  private

  def player_with_character(username, name)
    user = User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
    participation = @game_table.participations.create!(user: user, role: :player)
    character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: name,
                                                sheet: { "class" => "Guerrier", "level" => 1, "strength" => 16 })
    [user, character]
  end

  def give(key, quantity: 1)
    entry = Catalogs::TableCatalog.new(@game_table).entries("item").find_by!(key: key)
    @brune.inventory_items.create!(InventoryItem.from_entry(entry, quantity: quantity).attributes.compact)
  end
end
