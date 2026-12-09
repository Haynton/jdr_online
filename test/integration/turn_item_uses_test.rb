require "test_helper"

# The window « Objets » of the card of a player's turn (decisions of 4 December): an item of the bag used spends
# the action of the turn its category says (a potion: the bonus action), one taken away when it is used up, a line in
# the feed; a weapon drawn or stowed spends the interaction (TurnItems::Use, TurnItems::WeaponSwap,
# GameTables::BoardTokens::ItemUsesController, WeaponSwapsController)
class TurnItemUsesTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  TURN_ACTIONS = [{ "key" => "action", "label" => "Action" }, { "key" => "bonus_action", "label" => "Action bonus" },
                  { "key" => "interaction", "label" => "Interaction" }].freeze
  ITEM_USES = { "turn_action" => "action", "weapon_swap" => "interaction",
                "categories" => [{ "category" => "Potion", "turn_action" => "bonus_action",
                                   "consumed" => true }] }.freeze

  setup do
    build_the_table
    declare_the_item_uses
    start_the_turns
    sign_in @player
    @potion = @grom_token.character.inventory_items.create!(name: "Potion de soins", quantity: 2,
                                                            properties: { "category" => "Potion" })
    @rope = @grom_token.character.inventory_items.create!(name: "Corde", properties: { "category" => "Équipement" })
    @axe = @grom_token.character.inventory_items.find_by!(name: "Hache")
  end

  test "the window lists the bag but the weapons, with what each spends, then the weapons to draw or stow" do
    get new_game_table_board_token_item_use_path(@game_table, @grom_token)

    assert_response :ok
    assert_select "label[title='Potion · un exemplaire en moins']", text: /Potion de soins\s+×.2 · Action bonus/m
    assert_select "label[title='Équipement']", text: /Corde\s+×.1 · Action/m
    assert_select "input[type=radio][value='#{@axe.id}']", count: 0
    assert_select "form[action$='weapon_swap'] button[aria-label='Ranger « Hache »']"
  end

  test "a potion spends the bonus action and one is drunk; the action is still there for the rope" do
    use(@potion)

    assert_response :ok
    assert_equal 1, @potion.reload.quantity
    assert_equal ["bonus_action"], @grom_token.reload.turn_actions_spent
    assert_equal %w[item_used Potion\ de\ soins], last_line_of_the_feed
    assert_includes response.body, "game-room-inventory"

    use(@potion)
    assert_response :unprocessable_content
    assert_equal 1, @potion.reload.quantity, "its bonus action is used"

    use(@rope)
    assert_equal %w[bonus_action action], @grom_token.reload.turn_actions_spent
    assert_equal 1, @rope.reload.quantity, "a rope is kept"
  end

  test "a weapon stowed spends the interaction and takes its attack away; drawing another waits for the next turn" do
    swap(@axe)

    assert_response :ok
    assert_not @axe.reload.equipped?
    assert_equal ["interaction"], @grom_token.reload.turn_actions_spent
    assert_equal %w[weapon_stowed Hache], last_line_of_the_feed

    swap(@axe)
    assert_response :unprocessable_content
    assert_not @axe.reload.equipped?
  end

  test "a cursed weapon in hand stays there; a weapon is not used, nor an item of another" do
    @axe.update!(properties: @axe.properties.merge("curse" => "Elle a soif de sang."))
    swap(@axe)
    assert_response :unprocessable_content
    assert @axe.reload.equipped?

    use(@axe)
    assert_response :unprocessable_content

    other = @game_table.characters.create!(kind: :npc, name: "Marchand")
    use(other.inventory_items.create!(name: "Lanterne"))
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "« Objets » greys when nothing is left: no item whose action is left, no weapon to draw or stow" do
    helpers = ApplicationController.helpers
    assert_nil helpers.item_uses_greyed_reason(@grom_token)

    [@potion, @rope].each(&:destroy!)
    @grom_token.reload
    assert_nil helpers.item_uses_greyed_reason(@grom_token), "the axe can still be stowed"

    @grom_token.update!(turn_actions_spent: ["interaction"])
    assert_equal I18n.t("game_rooms.turn_panel.item_uses.nothing"), helpers.item_uses_greyed_reason(@grom_token)
  end

  test "out of its turn, or the game master: nothing" do
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    use(@potion)
    assert_response :unprocessable_content
    assert_equal 2, @potion.reload.quantity

    sign_in @game_master
    get new_game_table_board_token_item_use_path(@game_table, @grom_token)
    assert_response :not_found
  end

  private

  def declare_the_item_uses
    character_fields = CHARACTER_FIELDS.merge("turn_actions" => TURN_ACTIONS, "item_uses" => ITEM_USES,
                                              "attunement" => { "curse_from" => "curse" })
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => character_fields))
  end

  def use(item)
    post game_table_board_token_item_use_path(@game_table, @grom_token), params: { item_id: item.id },
                                                                         as: :turbo_stream
  end

  def swap(weapon)
    post game_table_board_token_weapon_swap_path(@game_table, @grom_token), params: { item_id: weapon.id },
                                                                            as: :turbo_stream
  end

  def last_line_of_the_feed
    line = @game_table.chat_messages.last
    [line.event_key, line.event_params["item"]]
  end
end
