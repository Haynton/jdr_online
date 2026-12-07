require "test_helper"

# What a condition keeps besides its key (Anthony's bug 11 of 6 December, SRD 5.2.1): the creature that frightens or
# grapples a character, its level of exhaustion; the critical hit up close on a paralyzed target; the unarmed strike
class ConditionSourcesAndLevelsTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  CONDITIONS = [
    { "key" => "frightened", "label" => "Effrayé", "has_source" => true,
      "attack_modes" => { "attacking" => "disadvantage", "attacking_when" => "source_in_sight" } },
    { "key" => "grappled", "label" => "Agrippé", "has_source" => true,
      "attack_modes" => { "attacking" => "disadvantage", "attacking_when" => "target_is_not_source" } },
    { "key" => "invisible", "label" => "Invisible", "unseen" => true },
    { "key" => "paralyzed", "label" => "Paralysé", "attack_modes" => { "critical_up_close" => true } },
    { "key" => "exhaustion", "label" => "Épuisement", "levels" => 6,
      "per_level" => { "d20_penalty" => 2, "speed_penalty" => 1.5 } },
    { "key" => "deafened", "label" => "Assourdi" }
  ].freeze
  UNARMED_STRIKE = { "name" => "Frappe à mains nues", "damage" => 1, "damage_type" => "bludgeoning" }.freeze

  setup do
    build_the_table
    fields = @game_table.template_snapshot["character_fields"]
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge(
      "character_fields" => fields.merge("conditions" => CONDITIONS,
                                         "weapon_attacks" => fields["weapon_attacks"].merge(
                                           "unarmed_strike" => UNARMED_STRIKE
                                         ))
    ))
    @grom = @grom_token.character
    start_the_turns
  end

  test "frightened attacks with disadvantage while its source is in sight on the map, never hidden nor unseen" do
    give(@grom, "frightened", source: @far_goblin.character)
    attack_the_goblin(FixedDice.new(15, 4, 3))
    assert_equal [4 + 3, "Désavantage", ["Effrayé"]], last_roll

    @far_goblin.update!(hidden: true)
    attack_the_goblin(FixedDice.new(15, 4, 3))
    assert_equal [15 + 3, nil, nil], last_roll

    @far_goblin.update!(hidden: false)
    give(@far_goblin.character, "invisible")
    attack_the_goblin(FixedDice.new(15, 4, 3))
    assert_equal [15 + 3, nil, nil], last_roll
  end

  test "frightened without a known source attacks with disadvantage, wherever the creature is" do
    give(@grom, "frightened")

    attack_the_goblin(FixedDice.new(15, 4, 3))

    assert_equal [4 + 3, "Désavantage", ["Effrayé"]], last_roll
  end

  test "grappled attacks another creature than its grappler with disadvantage, its grappler without" do
    give(@grom, "grappled", source: @far_goblin.character)
    attack_the_goblin(FixedDice.new(15, 4, 3))
    assert_equal [4 + 3, "Désavantage", ["Agrippé"]], last_roll

    give(@grom, "grappled", source: @goblin.character)
    attack_the_goblin(FixedDice.new(15, 4, 3))
    assert_equal [15 + 3, nil, nil], last_roll
  end

  test "a hit up close on a paralyzed creature is critical, its dice twice; from afar, a plain hit" do
    give(@goblin.character, "paralyzed")
    attack_the_goblin(FixedDice.new(12, 3, 4))
    line = @game_table.chat_messages.last
    assert_equal "weapon_attack_critical", line.event_key
    assert_equal 3 + 4 + 3, line.event_params["damage"]

    give(@far_goblin.character, "paralyzed")
    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 1, @far_goblin.id, random: FixedDice.new(18, 18, 3)).call
    assert_equal "weapon_attack_hit", @game_table.chat_messages.last.event_key
  end

  test "each level of exhaustion takes 2 from the d20 of an attack, said with the attack" do
    give(@grom, "exhaustion")
    @grom.change_condition_level("exhaustion", 1)
    @grom.save!

    attack_the_goblin(FixedDice.new(15, 4))

    params = @game_table.chat_messages.last.event_params
    assert_equal 15 + 3 - 4, params["to_hit"]
    assert_equal({ "value" => 4, "conditions" => ["Épuisement 2"] }, params["condition_penalty"])
  end

  test "exhaustion takes from a roll asked of a d20, from the initiative and from the speed, never under 0" do
    give(@grom, "exhaustion")
    3.times { @grom.change_condition_level("exhaustion", 1) }
    @grom.save!

    asked = @game_table.roll_requests.create!(sides: 20, bonus: 1)
    answer = RollRequestAnswer.new(roll_request: asked, participation: @grom.participation)
    assert_equal 1 - 8, answer.modifier
    assert_equal 1, RollRequestAnswer.new(roll_request: @game_table.roll_requests.create!(sides: 6, bonus: 1),
                                          participation: @grom.participation).modifier
    assert_equal(-8, DiceRolls::InitiativeModifier.new({}).of(@grom))

    walk_at(9)
    assert_equal 2, @grom_token.reload.speed_cells
    walk_at(4)
    assert_equal 0, @grom_token.reload.speed_cells
  end

  test "the level of a condition goes up to the levels of the template, and the condition goes away under 1" do
    give(@grom, "exhaustion")
    assert_equal 1, @grom.condition_level("exhaustion")

    7.times { @grom.change_condition_level("exhaustion", 1) }
    assert_equal 6, @grom.condition_level("exhaustion")

    6.times { @grom.change_condition_level("exhaustion", -1) }
    assert_not_includes @grom.conditions, "exhaustion"
    assert_empty @grom.condition_details
  end

  test "a condition keeps only a source of the table on a condition that has one, and a level it has" do
    @grom.add_condition("frightened", source_id: @goblin.character_id)
    assert_predicate @grom, :valid?

    stranger = GameTable.create!(name: "Ailleurs").characters.create!(kind: :monster, name: "Ombre")
    [{ "frightened" => { "source_id" => stranger.id } }, { "deafened" => { "source_id" => @goblin.character_id } },
     { "exhaustion" => { "level" => 7 } }, { "exhaustion" => { "level" => "2" } },
     { "frightened" => { "rank" => 1 } }].each do |details|
      @grom.conditions = %w[frightened deafened exhaustion]
      @grom.condition_details = details
      assert_not @grom.valid?, details
    end
  end

  test "a source deleted is forgotten: the condition stays, and the character saves again" do
    give(@grom, "frightened", source: @far_goblin.character)

    @far_goblin.character.destroy!

    @grom.reload
    assert_includes @grom.conditions, "frightened"
    assert_empty @grom.condition_details
    assert_not_includes @grom.tap(&:validate).errors.attribute_names, :conditions
  end

  test "a player's character removed with its player is forgotten too: the creature it grappled saves again" do
    goblin = @goblin.character
    give(goblin, "grappled", source: @grom)

    @grom.participation.destroy!

    goblin.reload
    assert_includes goblin.conditions, "grappled"
    assert_empty goblin.condition_details
    assert_not_includes goblin.tap(&:validate).errors.attribute_names, :conditions
  end

  test "the game master raises and lowers the level of a creature's condition from its chip" do
    give(@goblin.character, "exhaustion")
    sign_in @game_master
    path = game_table_board_token_condition_path(@game_table, @goblin, "exhaustion")

    patch path, params: { step: 5 }, as: :turbo_stream
    assert_equal 2, @goblin.character.reload.condition_level("exhaustion")

    2.times { patch path, params: { step: -1 }, as: :turbo_stream }
    assert_not_includes @goblin.character.reload.conditions, "exhaustion"
  end

  test "the game master gives a creature a condition with its source" do
    sign_in @game_master

    post game_table_board_token_conditions_path(@game_table, @goblin),
         params: { key: "frightened", source_id: @grom.id }, as: :turbo_stream

    assert_equal @grom.id, @goblin.character.reload.condition_source_id("frightened")
  end

  test "an unarmed strike deals 1 plus the modifier of Strength, without dice" do
    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 2, @goblin.id, random: FixedDice.new(14)).call

    params = @game_table.chat_messages.last.event_params
    assert_equal [14 + 3, 1 + 3, true], params.values_at("to_hit", "damage", "flat_damage")
    assert_equal 10 - 4, @goblin.character.reload.sheet["hp"]["current"]
  end

  private

  def give(character, condition, source: nil)
    character.reload.add_condition(condition, source_id: source&.id)
    character.save!
  end

  def attack_the_goblin(dice)
    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 0, @goblin.id, random: dice).call
  end

  def last_roll
    @game_table.chat_messages.last.event_params.values_at("to_hit", "mode", "mode_conditions")
  end

  # A speed field read by the grid, Grom walking that many metres
  def walk_at(metres)
    snapshot = @game_table.template_snapshot.deep_dup
    fields = snapshot["character_fields"]
    fields["grid"] = fields["grid"].merge("speed_from" => "speed")
    fields["fields"] |= [{ "key" => "speed", "label" => "Vitesse", "type" => "number" }]
    @game_table.update!(template_snapshot: snapshot)
    @grom.reload.update!(sheet: @grom.sheet.merge("speed" => metres))
  end
end
