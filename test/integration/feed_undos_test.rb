require "test_helper"
require "turbo/broadcastable/test_helper"

# « Annuler » of the game master on a line of the feed (FeedUndos, GameTables::ChatMessages::UndoingsController): an
# attack undone gives back the hit points it took and the action it spent, and stays in the feed, struck through
class FeedUndosTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper
  include TurnAttackBoard

  setup do
    build_the_table
    start_the_turns
  end

  test "the game master undoes a hit: the hit points and the action come back, the line is struck through for all" do
    line = attack_the_goblin(FixedDice.new(9, 4)) # 12 against an armour class of 12, 4 + 3 damage
    assert_equal 3, @goblin.reload.hit_points["current"]
    sign_in @game_master

    table_stream = assert_queries_match(/FROM "characters" .*FOR UPDATE/) do
      capture_turbo_stream_broadcasts(@game_table) { undo(line) }
    end

    assert_response :ok
    assert line.reload.undone?
    assert_equal 10, @goblin.reload.hit_points["current"]
    assert_empty @grom_token.reload.turn_actions_spent
    struck = table_stream.find { |stream| stream["target"] == ActionView::RecordIdentifier.dom_id(line) }
    assert_includes struck.text, "Annulée par le MJ"
    assert struck.at_css("s")
    assert_not struck.at_css("form"), "no « Annuler » on a line undone"
  end

  test "a miss undone gives back the action alone; a line undone twice is refused" do
    line = attack_the_goblin(FixedDice.new(8)) # 11: missed
    sign_in @game_master

    undo(line)
    assert_empty @grom_token.reload.turn_actions_spent
    assert_equal 10, @goblin.reload.hit_points["current"]

    @grom_token.update!(turn_actions_spent: ["action"])
    undo(line)
    assert_response :unprocessable_content
    assert_equal ["action"], @grom_token.reload.turn_actions_spent
  end

  test "only the game master undoes, and only a line the registry knows" do
    line = attack_the_goblin(FixedDice.new(9, 4))
    sign_in @player
    undo(line)
    assert_response :not_found
    assert_not line.reload.undone?

    sign_in @game_master
    message = ChatMessage.post(@game_table, @game_master, "Bonsoir")
    undo(message)
    assert_response :not_found
  end

  test "the line offers « Annuler » in the chat of the game master only" do
    attack_the_goblin(FixedDice.new(9, 4))

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "[data-game-room-chat][data-game-master] form[data-turbo-confirm*='Gobelin retrouve 7 PV']" \
                  "[data-confirm-button=\"Annuler l'attaque\"][data-cancel-button=\"Garder l'attaque\"]"

    sign_in @player
    get game_table_path(@game_table)
    assert_select "[data-game-room-chat][data-game-master]", count: 0
  end

  private

  def attack_the_goblin(dice)
    roll_the_damage(TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: dice).call, dice)
  end

  def undo(line)
    post game_table_chat_message_undoing_path(@game_table, line), as: :turbo_stream
  end
end
