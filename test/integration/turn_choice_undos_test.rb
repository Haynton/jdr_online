require "test_helper"
require "turbo/broadcastable/test_helper"

# « Annuler » of the game master on the lines of the windows of the turn (decisions of Anthony, 4 December: everything
# back as before): a general action (its effect too, on that turn), an item used (the last one used up made again), a
# weapon drawn or stowed, a spell cast (its slot, and the concentration it ended) (FeedUndos::GeneralAction, ItemUse,
# WeaponSwap, SpellCast)
class TurnChoiceUndosTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper
  include TurnAttackBoard

  TURN_ACTIONS = [{ "key" => "action", "label" => "Action" }, { "key" => "bonus_action", "label" => "Action bonus" },
                  { "key" => "interaction", "label" => "Interaction" }].freeze
  POTIONS = { "category" => "Potion", "turn_action" => "bonus_action", "consumed" => true }.freeze
  ITEM_USES = { "turn_action" => "action", "weapon_swap" => "interaction", "categories" => [POTIONS] }.freeze
  GENERAL_ACTIONS = [{ "key" => "dash", "label" => "Foncer", "turn_action" => "action", "effect" => "dash" }].freeze
  SPELL_CASTING = { "casting_time_from" => "casting_time", "concentration_from" => "concentration",
                    "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" }] }.freeze
  # Always prepared: they count in no group of the class (CharacterSpellsValidator)
  SPELLS = [{ "key" => "blur", "name" => "Flou", "level" => 2, "always_prepared" => true,
              "properties" => { "level" => 2, "casting_time" => "Action", "concentration" => true } }].freeze

  setup do
    build_the_table
    declare_the_windows_of_the_turn
    start_the_turns
    @grom = @grom_token.character
  end

  test "« Foncer » undone: the action comes back and the speed added goes; the line is struck through" do
    line = GeneralActions::Take.new(@grom_token, "dash").call
    assert_equal 12, @grom_token.reload.allowance_cells
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "form[data-turbo-confirm=?][data-confirm-button=?]",
                  "Annuler « Foncer » de Grom ? « Action » lui revient.", "Annuler l'action"

    undo(line)

    assert_response :ok
    assert line.reload.undone?
    assert_empty @grom_token.reload.turn_actions_spent
    assert_equal 6, @grom_token.allowance_cells
  end

  test "the last potion drunk goes back into the bag, the bonus action with it, and the bag of its player again" do
    @grom.inventory_items.create!(name: "Potion de soins", description: "Rend des PV.",
                                  properties: { "category" => "Potion" })
    line = use("Potion de soins")
    assert_nil @grom.inventory_items.find_by(name: "Potion de soins")
    sign_in @game_master

    player_streams = capture_turbo_stream_broadcasts([@game_table, @grom.participation]) { undo(line) }

    potion = @grom.inventory_items.find_by!(name: "Potion de soins")
    assert_equal [1, "Potion", "Rend des PV."], [potion.quantity, potion.properties["category"], potion.description]
    assert_empty @grom_token.reload.turn_actions_spent
    assert_not_includes player_streams.pluck("action"), "refresh"
    assert_includes player_streams.pluck("target"), InventorySender::INVENTORY_ID
  end

  test "a potion that was not the last one: one more in the bag; a rope kept stays as it is" do
    potion = @grom.inventory_items.create!(name: "Potion de soins", quantity: 2, properties: { "category" => "Potion" })
    sign_in @game_master

    undo(use("Potion de soins"))
    assert_equal 2, potion.reload.quantity

    rope = @grom.inventory_items.create!(name: "Corde", properties: { "category" => "Équipement" })
    undo(use("Corde"))
    assert_equal 1, rope.reload.quantity
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "a weapon stowed comes back in hand, its interaction with it" do
    axe = @grom.inventory_items.find_by!(name: "Hache")
    line = TurnItems::WeaponSwap.new(@grom_token, axe.id).call
    assert_not axe.reload.equipped?
    sign_in @game_master

    undo(line)

    assert axe.reload.equipped?
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "a spell undone: the slot comes back, the concentration it ended is held again, its line struck through" do
    @grom.update!(concentration_spell: "Bénédiction")
    TurnSpells::Cast.new(@grom_token, "blur", "2").call
    ended_line, line = @game_table.chat_messages.last(2)
    assert_equal({ "2" => 1 }, @grom.reload.spell_slots_used)
    sign_in @game_master

    undo(line)

    assert_response :ok
    assert_equal 0, @grom.reload.spell_slots_used["2"]
    assert_equal "Bénédiction", @grom.concentration_spell
    assert ended_line.reload.undone?
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "on a new turn of Grom, nothing of it is spent again; the slot still comes back, the concentration ends" do
    line = TurnSpells::Cast.new(@grom_token, "blur", "2").call
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    @game_table.turn_by_turn.update!(current_board_token: @grom_token)
    sign_in @game_master

    undo(line)

    assert_empty @grom_token.reload.turn_actions_spent
    assert_equal 0, @grom.reload.spell_slots_used["2"]
    assert_nil @grom.concentration_spell
  end

  test "a line written before it kept its action of the turn is not offered, nor undone" do
    line = ChatMessage.record_event(@game_table, "item_used", fighter: "Grom", item: "Corde",
                                                              fighter_token_id: @grom_token.id)
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{ActionView::RecordIdentifier.dom_id(line)} form", count: 0

    undo(line)
    assert_response :not_found
  end

  private

  # Grom walks 9 m (6 cells of 1.5 m), is a mage of level 3 (2 slots of level 2) who knows « Flou »
  def declare_the_windows_of_the_turn
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => character_fields))
    sheet = @grom_token.character.sheet.merge("class" => "Mage", "level" => 3, "speed" => 9)
    @grom_token.character.update!(sheet:, spells: SPELLS)
  end

  def character_fields
    CHARACTER_FIELDS.merge(EquipmentSpellsTemplateBuilder.character_fields).except("creation_steps").merge(
      "fields" => CHARACTER_FIELDS["fields"] + extra_fields, "turn_actions" => TURN_ACTIONS,
      "grid" => CHARACTER_FIELDS["grid"].merge("speed_from" => "speed"), "item_uses" => ITEM_USES,
      "spell_casting" => SPELL_CASTING, "general_actions" => GENERAL_ACTIONS
    )
  end

  def extra_fields
    EquipmentSpellsTemplateBuilder.fields.select { |field| %w[class level].include?(field["key"]) } +
      [{ "key" => "speed", "label" => "Vitesse", "type" => "number" }]
  end

  def use(name)
    TurnItems::Use.new(@grom_token.reload, @grom.inventory_items.find_by!(name:).id).call
    @game_table.chat_messages.last
  end

  def undo(line)
    post game_table_chat_message_undoing_path(@game_table, line), as: :turbo_stream
  end
end
