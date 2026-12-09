require "test_helper"

# The attacks of an NPC or an enemy from the card of its turn (decisions of Anthony, 5 December): a target out of the
# reach of the attack greyed and refused (TurnAttacks::CreatureReach), a target at long range rolled with
# disadvantage, and on its turn its attacks counted, the first spending its action, no more than its « Attaques
# multiples » (TurnAttacks::CreatureAttackCount)
class CreatureTurnAttacksTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  ATTACKS = [
    { "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants", "reach" => 1.5 },
    { "name" => "Arc court", "to_hit" => 4, "damage" => "1d6+2 perforants", "range_normal" => 24, "range_long" => 96 }
  ].freeze

  setup do
    build_the_table
    give_the_goblin_its_attacks(attacks_per_action: 1)
    sign_in @game_master
  end

  test "an attack that reaches nobody is greyed, the next chosen; at long range, the pill says so" do
    move_grom_away

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)

    assert_select "fieldset[data-line='0'] input[name=target][value='#{@grom_token.id}']", count: 0
    # The scimitar greyed, the bow that reaches him chosen instead
    assert_select "input[name=attack][value='0'][disabled]"
    assert_select "input[name=attack][value='1'][checked]"
    assert_select "[data-turn-attack-form-target=step]", text: "Cliquez sur le plateau un personnage allumé."
    assert_select "fieldset[data-line='1'] label", text: /désavantage/
    assert_select "button[name=part][value=hit][disabled]"
  end

  test "a target out of reach is refused; at long range, the d20 is rolled twice and the lowest kept" do
    move_grom_away
    path = game_table_board_token_attack_roll_path(@game_table, @goblin)

    post path, params: { attack: 0, part: "hit", target: @grom_token.id }
    assert_response :unprocessable_content

    target = TurnAttacks::CreatureTargets.new(@goblin).find(@grom_token.id)
    dice = FixedDice.new(18, 3)
    line = DiceRolls::CreatureAttackRecorder.new(@goblin, ATTACKS.second, "hit", target:, random: dice).call
    assert_equal 7, line.event_params["total"]
  end

  test "the game master chooses its mode and its bonuses, as a player does: advantage, +2 and a blessing" do
    give_the_table_advantage
    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)
    assert_select "input[name=mode_key][value=advantage]"
    assert_select "input[name=situational_bonus]"
    assert_select "input[name=bonus_die][value='+1d4']"

    target = TurnAttacks::CreatureTargets.new(@goblin).find(@grom_token.id)
    choices = TurnAttacks::RollChoices.new(mode_key: "advantage", situational_bonus: 2, bonus_die: "+1d4")
    dice = FixedDice.new(3, 15, 3)
    line = DiceRolls::CreatureAttackRecorder.new(@goblin, ATTACKS.first, "hit", target:, random: dice)
                                            .with_choices(choices).call
    # 15 kept, + 4 + 2, + 3 of the blessing
    assert_equal [24, "1d20+6", "Avantage", 2],
                 line.event_params.values_at("total", "notation", "mode", "situational_bonus")
    assert_equal({ "notation" => "+1d4", "total" => 3 }, line.event_params["bonus_die"])

    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 0, part: "hit", target: @grom_token.id, from: "window", mode_key: "advantage" },
         as: :turbo_stream
    assert_select "[aria-labelledby=creature-attack-roll-title] p", text: "Avantage"
  end

  test "a mode the template does not declare refuses the roll" do
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 0, part: "hit", target: @grom_token.id, mode_key: "triple" }
    assert_response :unprocessable_content
  end

  test "a breath asked from the card of its turn spends its action, never that of another fighter" do
    start_the_goblin_turn
    ask_a_breath(spends_action_of: @goblin.id)
    assert_equal ["action"], @goblin.reload.turn_actions_spent

    @goblin.update!(turn_actions_spent: [])
    ask_a_breath(spends_action_of: @grom_token.id)
    ask_a_breath(spends_action_of: @goblin.id, damage: "")
    assert_empty @goblin.reload.turn_actions_spent
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "an attack without its reach in numbers is never out of reach: the game master judges it" do
    move_grom_away
    attack = ATTACKS.first.except("reach")

    assert_equal :normal, TurnAttacks::CreatureReach.new(attack, 1.5).status(60)
    assert_equal :out, TurnAttacks::CreatureReach.new(ATTACKS.first, 1.5).status(3)
    assert_equal :long, TurnAttacks::CreatureReach.new(ATTACKS.second, 1.5).status(30)
  end

  test "on its turn, its window of actions shows them; the first attack spends its action, one more is refused" do
    start_the_goblin_turn

    get game_table_board_token_action_window_path(@game_table, @goblin)
    assert_select "turbo-frame##{ActionWindowsHelper::FRAME} #turn-actions-#{@goblin.id}"

    attack_grom
    assert_response :ok
    @goblin.reload
    assert_equal [1, ["action"]], [@goblin.attacks_made, @goblin.turn_actions_spent]
    assert_select "turbo-stream[action=replace][target=action-window-verbs-#{@goblin.id}] button[disabled]"
    assert_select "turbo-stream[action=replace][target=turn-actions-#{@goblin.id}]"

    attack_grom
    assert_response :unprocessable_content
  end

  test "its « Attaques multiples »: « Attaquer » stays until the last, its window says which attack it is at" do
    give_the_goblin_its_attacks(attacks_per_action: 2)
    start_the_goblin_turn

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)
    assert_select "p", text: "Attaque 1 sur 2"

    attack_grom
    assert_select "turbo-stream[target=action-window-verbs-#{@goblin.id}] a[href$='/attack_roll/new']"
    assert_select "turbo-stream[target=action-window-verbs-#{@goblin.id}] [data-spec='turn-card.attacks-left']",
                  text: "1"
    attack_grom(part: "damage")
    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)
    assert_select "p", text: "Attaque 2 sur 2"

    attack_grom
    assert_select "turbo-stream[action=replace][target=action-window-verbs-#{@goblin.id}] button[disabled]"
    attack_grom
    assert_response :unprocessable_content
  end

  test "its next attack opens on the target and the attack of the one before, as a player's" do
    give_the_goblin_its_attacks(attacks_per_action: 2)
    give_grom_an_armour_class
    start_the_goblin_turn

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)
    assert_select "input[type=radio][name=target][checked]", count: 0
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 1, part: "hit", target: @grom_token.id, from: "window" }, as: :turbo_stream

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)
    assert_select "input#creature-attack-1-target-#{@grom_token.id}[checked]"
  end

  test "its action spent on something else refuses its first attack; given back, all its attacks come back" do
    start_the_goblin_turn
    post game_table_board_token_turn_actions_path(@game_table, @goblin, key: "action"), as: :turbo_stream

    attack_grom
    assert_response :unprocessable_content

    delete game_table_board_token_turn_action_path(@game_table, @goblin, "action"), as: :turbo_stream
    assert_select "turbo-stream[target=action-window-verbs-#{@goblin.id}] a[href$='/attack_roll/new']"
    attack_grom
    assert_response :ok

    delete game_table_board_token_turn_action_path(@game_table, @goblin, "action"), as: :turbo_stream
    assert_equal 0, @goblin.reload.attacks_made
  end

  test "out of its turn, nothing is counted" do
    start_the_turns

    2.times { attack_grom }

    assert_response :ok
    assert_equal 0, @goblin.reload.attacks_made
  end

  private

  def give_the_goblin_its_attacks(attacks_per_action:)
    fields = NPC_FIELDS["fields"] + [
      { "key" => "attacks", "label" => "Attaques", "type" => "attacks", "per_action_from" => "attacks_per_action" },
      { "key" => "attacks_per_action", "label" => "Attaques par action", "type" => "number", "min" => 1 }
    ]
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("npc_fields" => { "fields" => fields }))
    @goblin.character.update!(sheet: @goblin.sheet_in_play.merge("attacks" => ATTACKS,
                                                                 "attacks_per_action" => attacks_per_action))
  end

  def give_grom_an_armour_class
    armour = { "key" => "armor_class", "label" => "CA", "type" => "number", "game_room" => ["defense"] }
    character_fields = CHARACTER_FIELDS.merge("fields" => CHARACTER_FIELDS["fields"] + [armour])
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => character_fields))
    @grom_token.character.update!(sheet: @grom_token.character.sheet.merge("armor_class" => 12))
  end

  def give_the_table_advantage
    advantage = { "key" => "advantage", "label" => "Avantage", "dice" => 2, "keep" => "highest" }
    fields = @game_table.template_snapshot["character_fields"]
    modes = fields["dice_rolls"]["modes"] + [advantage]
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge(
      "character_fields" => fields.merge("dice_rolls" => { "modes" => modes })
    ))
  end

  # 27 m from the goblin: beyond its cimeterre, at long range of its bow
  def move_grom_away
    @grom_token.update!(column: 20, row: 2)
  end

  def start_the_goblin_turn
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
  end

  def ask_a_breath(**asked)
    roll_request = { participation_ids: [@grom_token.character.participation_id], sides: 20, count: 1, difficulty: 15,
                     damage: "4d6 feu", half_on_success: "1" }.merge(asked)
    post game_table_roll_requests_path(@game_table), params: { roll_request: }, as: :turbo_stream
    assert_response :ok
  end

  def attack_grom(part: "hit")
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 0, part:, target: @grom_token.id, from: "window" }, as: :turbo_stream
  end
end
