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

  test "the game master gives an item to a player, back to the room with a message" do
    sign_in @game_master

    assert_difference("@character.inventory_items.count", 1) do
      post game_table_item_gift_path(@game_table), params: { key: "dagger", character_id: @character.id, quantity: 3 }
    end
    assert_redirected_to game_table_path(@game_table)
    item = @character.inventory_items.last
    assert_equal ["dagger", "Dague", 3], [item.key, item.name, item.quantity]
    assert_equal "3 × « Dague » donnés à Aria.", flash[:notice]
    # The room of the player is refreshed: their inventory, weight and speed show the gift at once
    broadcasts = capture_turbo_stream_broadcasts([@game_table, @character.participation])
    assert_equal(["refresh"], broadcasts.map { |element| element["action"] })
  end

  test "the panel of the items has a window to give one, for the game master only" do
    sign_in @game_master
    open_room_panel(@game_table, "items")
    assert_select "#game-room-panel-items-content button[data-action='item-gift#open'][data-item-gift-key-param=dagger]"
    assert_select "#game-room-panel-items-content dialog form[action=?] input[type=radio][value=?]",
                  game_table_item_gift_path(@game_table), @character.id.to_s
  end

  test "a player cannot give an item, nor an unknown item be given" do
    sign_in @player
    post game_table_item_gift_path(@game_table), params: { key: "dagger", character_id: @character.id }
    assert_response :not_found

    sign_in @game_master
    post game_table_item_gift_path(@game_table), params: { key: "excalibur", character_id: @character.id }
    assert_response :not_found
    assert_equal 0, @character.inventory_items.count
  end

  test "the game master gives an item to an enemy: the line of the feed is for him alone, no refresh of a player" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    sign_in @game_master

    post game_table_item_gift_path(@game_table), params: { key: "dagger", character_id: goblin.id }

    assert_equal ["Dague"], goblin.inventory_items.map(&:name)
    message = @game_table.chat_messages.last
    assert_equal ["item_given", true], [message.event_key, message.game_master_only]
    assert_empty capture_turbo_stream_broadcasts([@game_table, @character.participation])
  end

  test "the window to give lists the players, then the NPCs and enemies" do
    @game_table.characters.create!(kind: :monster, name: "Gobelin")
    sign_in @game_master
    open_room_panel(@game_table, "items")
    assert_select "#game-room-panel-items-content dialog fieldset", text: /Joueurs.*Aria.*PNJ et ennemis.*Gobelin.*Ennemi/m
  end

  test "an unfinished character cannot be given an item" do
    draft = @game_table.participations.create!(user: create_user("novice"), role: :player)
                       .create_character!(game_table: @game_table, kind: :pc, status: :draft, name: "Brouillon")
    sign_in @game_master
    post game_table_item_gift_path(@game_table), params: { key: "dagger", character_id: draft.id }
    assert_response :not_found
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
