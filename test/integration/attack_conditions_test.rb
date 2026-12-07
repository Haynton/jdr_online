require "test_helper"

# The conditions of the attacker and of its target give the d20 of an attack its mode (Anthony's bug 11 of
# 6 December, SRD 5.2.1), declared by the template on each condition (attack_modes): for the attacks of the players
# (TurnAttacks::WeaponAttack) and of the creatures (DiceRolls::CreatureAttackRecorder), opposite modes cancelling out
class AttackConditionsTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  ADVANTAGE = { "key" => "advantage", "label" => "Avantage", "dice" => 2, "keep" => "highest" }.freeze
  CONDITIONS = [
    { "key" => "poisoned", "label" => "Empoisonné", "attack_modes" => { "attacking" => "disadvantage" } },
    { "key" => "invisible", "label" => "Invisible",
      "attack_modes" => { "attacking" => "advantage", "attacked" => "disadvantage" } },
    { "key" => "prone", "label" => "À terre", "attack_modes" => { "attacking" => "disadvantage",
                                                                  "attacked" => "advantage",
                                                                  "attacked_from_afar" => "disadvantage" } },
    { "key" => "restrained", "label" => "Entravé",
      "attack_modes" => { "attacking" => "disadvantage", "attacked" => "advantage" } },
    { "key" => "reckless", "label" => "Téméraire",
      "attack_modes" => { "attacking" => "advantage", "attacking_ability" => "strength", "attacked" => "advantage" } },
    { "key" => "deafened", "label" => "Assourdi" }
  ].freeze

  setup do
    build_the_table
    fields = @game_table.template_snapshot["character_fields"]
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge(
      "character_fields" => fields.merge("conditions" => CONDITIONS,
                                         "dice_rolls" => { "modes" => fields["dice_rolls"]["modes"] + [ADVANTAGE] })
    ))
    start_the_turns
  end

  test "a poisoned attacker rolls two dice and keeps the lowest, the condition said with the mode" do
    give(@grom_token, "poisoned")

    attack_the_goblin(FixedDice.new(15, 4, 3))

    assert_equal [4 + 3, "Désavantage", ["Empoisonné"]], last_roll
  end

  test "a prone creature is attacked with advantage up close, with disadvantage from afar" do
    give(@goblin, "prone")
    attack_the_goblin(FixedDice.new(4, 15, 5))
    assert_equal [15 + 3, "Avantage", ["À terre"]], last_roll

    give(@far_goblin, "prone")
    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 1, @far_goblin.id, random: FixedDice.new(18, 3)).call
    assert_equal [3 + 2, "Désavantage", ["À terre"]], last_roll
  end

  test "the advantage of an invisible attacker and the disadvantages of the target cancel out: one die" do
    give(@grom_token, "invisible")
    give(@far_goblin, "prone")

    TurnAttacks::WeaponAttack.new(@grom_token, 1, @far_goblin.id, random: FixedDice.new(18, 3)).call

    assert_equal [18 + 2, nil, nil], last_roll
  end

  test "a condition limited to an ability gives its mode to the attacks made with it only" do
    give(@grom_token, "reckless")
    attack_the_goblin(FixedDice.new(4, 15, 5))
    assert_equal [15 + 3, "Avantage", ["Téméraire"]], last_roll

    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 1, @goblin.id, random: FixedDice.new(4, 15)).call
    assert_equal [4 + 2, nil, nil], last_roll
  end

  test "a condition without attack modes changes nothing" do
    give(@grom_token, "deafened")

    attack_the_goblin(FixedDice.new(9, 4))

    assert_equal [9 + 3, nil, nil], last_roll
  end

  test "a creature attacks a restrained character with advantage, said to the game master in the feed" do
    give(@grom_token, "restrained")
    attack = { "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" }
    target = TurnAttacks::CreatureTargets.new(@goblin).find(@grom_token.id)

    DiceRolls::CreatureAttackRecorder.new(@goblin, attack, "hit", target:, random: FixedDice.new(3, 17)).call

    line = @game_table.chat_messages.last
    assert_equal [17 + 4, "Avantage", ["Entravé"]], line.event_params.values_at("total", "mode", "mode_conditions")
    text = I18n.with_locale(:fr) { ApplicationController.helpers.chat_event_text(line) }
    assert_includes text, "(Avantage : Entravé)"
  end

  private

  def give(token, condition)
    holder = token.reload.conditions_holder
    holder.add_condition(condition)
    holder.save!
  end

  def attack_the_goblin(dice)
    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 0, @goblin.id, random: dice).call
  end

  # The total to hit, the mode and the conditions that gave it
  def last_roll
    @game_table.chat_messages.last.event_params.values_at("to_hit", "mode", "mode_conditions")
  end
end
