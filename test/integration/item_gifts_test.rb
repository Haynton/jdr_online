require "test_helper"
require "turbo/broadcastable/test_helper"

# The game master gives an item of the catalog of the table to a player, from the game room: a copy goes into the
# inventory of their character
class ItemGiftsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
  end

  test "the game master gives an item to a player: a bubble, the room left as it is, the player's inventory sent" do
    sign_in @game_master

    broadcasts = capture_turbo_stream_broadcasts([@game_table, @character.participation]) do
      assert_difference("@character.inventory_items.count", 1) do
        post game_table_item_gift_path(@game_table),
             params: { key: "dagger", character_ids: [@character.id], quantity: 3 }, as: :turbo_stream
      end
    end
    assert_response :ok
    assert_select "turbo-stream[action=append][targets=body] template [role=status]",
                  text: /3 × « Dague » donnés à Aria./
    item = @character.inventory_items.last
    assert_equal ["dagger", "Dague", 3], [item.key, item.name, item.quantity]
    assert_equal([["replace", PlayerTurnCardsHelper::CARD_ID], ["replace", InventorySender::INVENTORY_ID]],
                 broadcasts.map { |element| [element["action"], element["target"]] })
  end

  test "without JavaScript, a gift goes back to the room with its message" do
    sign_in @game_master
    post game_table_item_gift_path(@game_table), params: { key: "dagger", character_ids: [@character.id], quantity: 3 }
    assert_redirected_to game_table_path(@game_table)
    assert_equal "3 × « Dague » donnés à Aria.", flash[:notice]
  end

  test "the panel of the items has a window to give one, for the game master only" do
    sign_in @game_master
    open_room_panel(@game_table, "items")
    assert_select "#game-room-panel-items-content button[data-action='item-gift#open'][data-item-gift-key-param=dagger]"
    assert_select "#game-room-panel-items-content dialog form[action=?] input[type=checkbox][value=?]",
                  game_table_item_gift_path(@game_table), @character.id.to_s
  end

  test "a player cannot give an item, nor an unknown item be given" do
    sign_in @player
    post game_table_item_gift_path(@game_table), params: { key: "dagger", character_ids: [@character.id] }
    assert_response :not_found

    sign_in @game_master
    post game_table_item_gift_path(@game_table), params: { key: "excalibur", character_ids: [@character.id] }
    assert_response :not_found
    assert_equal 0, @character.inventory_items.count
  end

  test "the game master gives an item to an enemy: the line of the feed is for him alone, no refresh of a player" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    sign_in @game_master

    player_streams = capture_turbo_stream_broadcasts([@game_table, @character.participation]) do
      post game_table_item_gift_path(@game_table), params: { key: "dagger", character_ids: [goblin.id] }
    end

    assert_equal ["Dague"], goblin.inventory_items.map(&:name)
    message = @game_table.chat_messages.last
    assert_equal ["item_given", true], [message.event_key, message.game_master_only]
    assert_empty player_streams
  end

  test "the window to give lists the players, then the NPCs and enemies" do
    @game_table.characters.create!(kind: :monster, name: "Gobelin")
    sign_in @game_master
    open_room_panel(@game_table, "items")
    assert_select "#game-room-panel-items-content dialog fieldset",
                  text: /Joueurs.*Aria.*PNJ et ennemis.*Gobelin.*Ennemi/m
  end

  test "the game master gives an item to several characters at once, each its own copy and its line of the feed" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    sign_in @game_master

    post game_table_item_gift_path(@game_table),
         params: { key: "dagger", character_ids: [@character.id, goblin.id], quantity: 2 }, as: :turbo_stream

    assert_select "template [role=status]", text: /2 × « Dague » donnés à chacun : Aria et Gobelin./
    assert_equal [2, 2], [@character, goblin].map { |character| character.inventory_items.sole.quantity }
    assert_equal [false, true], @game_table.chat_messages.last(2).map(&:game_master_only)
  end

  test "a gift to nobody is refused in a bubble, the window left open" do
    sign_in @game_master
    post game_table_item_gift_path(@game_table), params: { key: "dagger" }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_select "template [role=alert]", text: /Choisissez au moins un personnage./
  end

  test "an unfinished character cannot be given an item" do
    draft = @game_table.participations.create!(user: create_user("novice"), role: :player)
                       .create_character!(game_table: @game_table, kind: :pc, status: :draft, name: "Brouillon")
    sign_in @game_master
    post game_table_item_gift_path(@game_table), params: { key: "dagger", character_ids: [draft.id] }
    assert_response :not_found
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
