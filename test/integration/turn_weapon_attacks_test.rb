require "test_helper"

# A weapon attack of a player on their turn (decisions of 4 December): the window « Attaquer » lists the weapons held
# and the creatures each reaches (TurnAttacks::Targets); the server rolls, takes the hit points of a creature hit and
# spends the action of the turn (TurnAttacks::WeaponAttack, GameTables::BoardTokens::WeaponAttacksController)
class TurnWeaponAttacksTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  setup { build_the_table }

  test "the window lists the weapons held and the creatures, nearest first, with how each weapon reaches them" do
    start_the_turns
    sign_in @player

    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)

    assert_response :ok
    assert_select "label", text: /Hache.*\+3 · 1d8\+3 tranchants · Corps à corps 1,5 m/m
    assert_select "label", text: %r{Arc court.*24/96 m}m
    assert_select "[data-line='0'] label", count: 2 do |labels|
      assert_match(/Gobelin\s.*1,5 m · À portée/m, labels.first.text)
      assert_match(/Gobelin 2.*45 m · Hors de portée/m, labels.last.text)
    end
    assert_select "[data-line='1'] label", text: /Gobelin 2.*45 m · Longue portée : désavantage/m
    assert_select "#turn-attack-0-target-#{@far_goblin.id}[disabled]"
  end

  test "a hit takes the hit points of the creature and spends the action; a second attack is refused" do
    start_the_turns
    sign_in @player

    post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id },
                                                                              as: :turbo_stream

    assert_response :ok
    line = @game_table.chat_messages.last
    assert_includes %w[weapon_attack_hit weapon_attack_critical weapon_attack_missed], line.event_key
    taken = line.event_params["hit_points_taken"]
    assert_equal 10 - taken, @goblin.reload.hit_points["current"]
    assert_equal ["action"], @grom_token.reload.turn_actions_spent

    post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id },
                                                                              as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal 1, @game_table.chat_messages.where(event_key: line.event_key).count
  end

  test "a creature out of reach, out of its turn, or the game master: no attack" do
    start_the_turns
    sign_in @player
    post game_table_board_token_weapon_attack_path(@game_table, @grom_token),
         params: { line: 0, target: @far_goblin.id }
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent

    sign_in @game_master
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_response :not_found

    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    sign_in @player
    post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id }
    assert_response :unprocessable_content
    assert_equal 10, @goblin.reload.hit_points["current"]
  end

  test "the armour class decides; a 20 always hits with its dice twice, a 1 always misses" do
    start_the_turns

    attack(FixedDice.new(9, 4)) # 9 + 3 = 12, the goblin's armour class: hit, 4 + 3 damage
    assert_equal ["weapon_attack_hit", 7], last_outcome
    attack(FixedDice.new(20, 4, 5)) # critical: 1d8 twice
    assert_equal ["weapon_attack_critical", 12], last_outcome
    attack(FixedDice.new(8)) # 8 + 3 = 11
    assert_equal ["weapon_attack_missed", 0], last_outcome
    goblin_sheet = @goblin.character.sheet
    @goblin.character.update!(sheet: goblin_sheet.merge("armor_class" => 30, "hp" => { "current" => 10, "max" => 10 }))
    attack(FixedDice.new(20, 1, 1)) # beyond any total, still a hit
    assert_equal ["weapon_attack_critical", 5], last_outcome
  end

  test "at long range the template's mode rolls two dice and keeps the lowest" do
    start_the_turns

    TurnAttacks::WeaponAttack.new(@grom_token, 1, @far_goblin.id, random: FixedDice.new(18, 3)).call

    line = @game_table.chat_messages.last
    assert_equal "weapon_attack_missed", line.event_key
    assert_equal 3 + 2, line.event_params["to_hit"]
    assert line.event_params["long_range"]
  end

  test "the player chooses advantage: two dice, the highest kept, the mode said in the feed" do
    give_the_table_advantage
    start_the_turns
    sign_in @player

    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_select "input[type=radio][name=mode_key][value=advantage]"
    post game_table_board_token_weapon_attack_path(@game_table, @grom_token),
         params: { line: 0, target: @goblin.id, mode_key: "advantage" }, as: :turbo_stream

    assert_response :ok
    assert_equal "Avantage", @game_table.chat_messages.last.event_params["mode"]
  end

  test "the advantage chosen and the disadvantage of a long range cancel out: one die" do
    give_the_table_advantage
    start_the_turns

    TurnAttacks::WeaponAttack.new(@grom_token, 1, @far_goblin.id, random: FixedDice.new(18, 3))
                             .with_mode("advantage").call

    line = @game_table.chat_messages.last
    assert_equal [18 + 2, nil], line.event_params.values_at("to_hit", "mode")
  end

  test "with advantage, the highest of two dice decides" do
    give_the_table_advantage
    start_the_turns

    TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(4, 15, 5))
                             .with_mode("advantage").call

    line = @game_table.chat_messages.last
    assert_equal ["weapon_attack_hit", 15 + 3], [line.event_key, line.event_params["to_hit"]]
  end

  test "a mode the template does not declare is refused" do
    start_the_turns

    assert_raises(TurnAttacks::WeaponAttack::Refused) do
      TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id).with_mode("triple").call
    end
  end

  test "the defenses of the creature against the type of the weapon: halved, none, said in the feed" do
    give_the_goblin_defenses("resistances" => ["tranchants"])
    start_the_turns

    attack(FixedDice.new(9, 6)) # hit, 6 + 3 = 9 slashing, halved and rounded down
    assert_equal ["weapon_attack_hit", 4], last_outcome
    assert_equal 6, @goblin.reload.hit_points["current"]
    line = @game_table.chat_messages.last
    assert_equal({ "defenses" => ["resistance"], "rolled_damage" => 9, "hit_points_taken" => 4 },
                 line.event_params.slice("defenses", "rolled_damage", "hit_points_taken"))
    I18n.with_locale(:fr) do
      assert_includes ApplicationController.helpers.chat_event_text(line), "dégâts tranchants (résistance, 9 lancés)"
    end

    give_the_goblin_defenses("immunities" => ["tranchants"])
    attack(FixedDice.new(9, 6))
    assert_equal ["weapon_attack_hit", 0], last_outcome
    assert_equal 6, @goblin.reload.hit_points["current"]
  end

  private

  # The goblin's sheet lists the damage types it withstands (FieldTypes::Picks, damage_defense)
  def give_the_goblin_defenses(defenses)
    defense_fields = DamageDefenses::KINDS.zip(%w[immunities resistances vulnerabilities]).map do |kind, key|
      { "key" => key, "label" => key, "type" => "picks", "options" => ["tranchants"], "damage_defense" => kind }
    end
    npc_fields = { "fields" => TurnAttackBoard::NPC_FIELDS["fields"] + defense_fields }
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("npc_fields" => npc_fields))
    goblin = @goblin.character
    goblin.update!(sheet: goblin.sheet.except("immunities", "resistances", "vulnerabilities").merge(defenses))
  end

  # A new action for each attack: the rolls only are checked here
  def give_the_table_advantage
    advantage = { "key" => "advantage", "label" => "Avantage", "dice" => 2, "keep" => "highest" }
    fields = @game_table.template_snapshot["character_fields"]
    modes = fields["dice_rolls"]["modes"] + [advantage]
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge(
      "character_fields" => fields.merge("dice_rolls" => { "modes" => modes })
    ))
  end

  def attack(dice)
    @grom_token.update!(turn_actions_spent: [])
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 0, @goblin.id, random: dice).call
  end

  def last_outcome
    line = @game_table.chat_messages.last
    [line.event_key, line.event_params["damage"]]
  end
end
