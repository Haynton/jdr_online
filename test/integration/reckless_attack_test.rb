require "test_helper"

# Reckless Attack (Anthony's bug 11 of 6 December, SRD 5.2.1): a barbarian with the feature ticks it in « Attaquer »
# and takes the condition the template offers with it (TurnAttacks::TakenConditions): advantage to his Strength
# attacks, the attacks against him too (TurnAttacks::ConditionModes), until his next turn starts
# (TurnByTurns::NextTurn)
class RecklessAttackTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  ADVANTAGE = { "key" => "advantage", "label" => "Avantage", "dice" => 2, "keep" => "highest" }.freeze
  RECKLESS = { "key" => "reckless", "label" => "Téméraire",
               "attack_modes" => { "attacking" => "advantage", "attacking_ability" => "strength",
                                   "attacked" => "advantage" },
               "taken_with_feature" => "barbarian-reckless-attack", "ends_at_turn_start" => true }.freeze
  BARBARIAN = { "key" => "class", "label" => "Classe", "type" => "choice", "options" => %w[Barbare Magicien],
                "effects" => { "Barbare" => { "features_by_level" => { "1" => ["barbarian-reckless-attack"] } } } }
              .freeze

  setup do
    build_the_table
    modes = CHARACTER_FIELDS["dice_rolls"]["modes"] + [ADVANTAGE]
    fields = CHARACTER_FIELDS.merge("fields" => CHARACTER_FIELDS["fields"] + [BARBARIAN], "conditions" => [RECKLESS],
                                    "dice_rolls" => { "modes" => modes })
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => fields))
    @game_table.catalog_entries.create!(kind: "feature", key: "barbarian-reckless-attack", name: "Attaque téméraire",
                                        description: "Avantage à vos attaques de Force, et contre vous.")
    @grom = @grom_token.character
    @grom.update!(sheet: @grom.sheet.merge("class" => "Barbare"))
    start_the_turns
    sign_in @player
  end

  test "the barbarian finds Reckless Attack in « Attaquer », named and explained by his feature" do
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)

    assert_select "input[type=checkbox][name=taken_condition][value=reckless]"
    assert_select "label", text: /Attaque téméraire/
    assert_select "p", text: "Avantage à vos attaques de Force, et contre vous."
  end

  test "no Reckless Attack without the feature, nor once reckless already" do
    @grom.update!(sheet: @grom.sheet.merge("class" => "Magicien"))
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_select "input[name=taken_condition]", count: 0

    @grom.update!(sheet: @grom.sheet.merge("class" => "Barbare"), conditions: ["reckless"])
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_select "input[name=taken_condition]", count: 0
  end

  test "attacking recklessly, he takes the condition and rolls his axe with advantage" do
    post game_table_board_token_weapon_attack_path(@game_table, @grom_token),
         params: { line: 0, target: @goblin.id, taken_condition: "reckless" }, as: :turbo_stream

    assert_response :ok
    assert_equal ["reckless"], @grom.reload.conditions
    assert_equal ["Avantage", ["Téméraire"]], @game_table.chat_messages.last.event_params.values_at("mode",
                                                                                                    "mode_conditions")
  end

  test "a condition he is not offered refuses the attack, nothing spent" do
    @grom.update!(sheet: @grom.sheet.merge("class" => "Magicien"))

    post game_table_board_token_weapon_attack_path(@game_table, @grom_token),
         params: { line: 0, target: @goblin.id, taken_condition: "reckless" }, as: :turbo_stream

    assert_response :unprocessable_content
    assert_empty @grom.reload.conditions
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "a creature attacks the reckless barbarian with advantage" do
    @grom.update!(conditions: ["reckless"])
    attack = { "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" }
    target = TurnAttacks::CreatureTargets.new(@goblin).find(@grom_token.id)

    DiceRolls::CreatureAttackRecorder.new(@goblin, attack, "hit", target:, random: FixedDice.new(3, 17)).call

    assert_equal [17 + 4, "Avantage"], @game_table.chat_messages.last.event_params.values_at("total", "mode")
  end

  test "the condition ends as his next turn starts, sent to the table" do
    @grom.update!(conditions: ["reckless"])
    @game_table.turn_by_turn.update!(current_board_token: @far_goblin)
    sign_in @game_master

    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      post game_table_next_turn_path(@game_table), params: { from: @far_goblin.id }, as: :turbo_stream
    end

    assert_equal @grom_token, @game_table.turn_by_turn.reload.current_board_token
    assert_empty @grom.reload.conditions
    assert(broadcasts.any? { |stream| stream["targets"] == "#character-#{@grom.id}-conditions" })
  end

  test "it lasts while the others play" do
    @grom.update!(conditions: ["reckless"])

    TurnByTurns::NextTurn.new(@game_table).call

    assert_equal ["reckless"], @grom.reload.conditions
  end
end
