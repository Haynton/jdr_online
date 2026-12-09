require "test_helper"

# A weapon attack of a player on their turn (decisions of 4 December): the window « Attaquer » lists the weapons held
# and the creatures each reaches (TurnAttacks::Targets); the server rolls, takes the hit points of a creature hit and
# spends the action of the turn (TurnAttacks::WeaponAttack, GameTables::BoardTokens::WeaponAttacksController)
class TurnWeaponAttacksTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  setup { build_the_table }

  test "the window lists the weapons held, one line each, and only the creatures each reaches, chosen on the board" do
    start_the_turns
    sign_in @player

    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)

    assert_response :ok
    assert_select "label[title='+3 · 1d8+3 tranchants']", text: /Hache\s*1,5 m/m
    assert_select "label", text: /Arc court\s*24 m/m
    assert_select "p[role=status]", text: "Cliquez sur le plateau une créature allumée."
    assert_select "[data-line='0'] label", count: 1, text: /Gobelin\s.*1,5 m/m
    assert_select "#turn-attack-0-target-#{@far_goblin.id}", count: 0
    assert_select "[data-line='1'] label", text: /Gobelin 2.*45 m · désavantage/m
  end

  test "a hit takes the hit points of the creature and spends the action; a second attack is refused" do
    start_the_turns
    sign_in @player

    # Its hit points live on its character, locked like a change of the game master (BoardTokens::HitPointsController)
    assert_queries_match(/FROM "characters" .*FOR UPDATE/) do
      post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id },
                                                                                as: :turbo_stream
    end

    assert_response :ok
    line = @game_table.chat_messages.last
    assert_includes %w[weapon_attack_hit weapon_attack_critical weapon_attack_missed], line.event_key
    if line.event_params["damage_pending"]
      post game_table_board_token_weapon_damage_path(@game_table, @grom_token), params: { chat_message_id: line.id },
                                                                                as: :turbo_stream
    end
    taken = line.reload.event_params["hit_points_taken"]
    assert_equal 10 - taken, @goblin.reload.hit_points["current"]
    assert_equal ["action"], @grom_token.reload.turn_actions_spent

    post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id },
                                                                              as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal 1, @game_table.chat_messages.where(event_key: line.event_key).count
  end

  test "a weapon that reaches no creature is greyed, « Hors de portée »; the first one that reaches is chosen" do
    @goblin.update!(column: 9, row: 1)
    start_the_turns
    sign_in @player

    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)

    assert_select "input[name=line][value='0'][disabled]"
    assert_select "label", text: /Hache\s*Hors de portée/m
    assert_select "input[name=line][value='1'][checked]:not([disabled])"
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
    line = @game_table.chat_messages.last
    assert_equal "Avantage", line.event_params["mode"]
    assert render_the_roll_window(line, game_master: false).at_css("p", text: "Avantage"), "why two dice roll"
  end

  test "the weapons keep their rank once one is changed: the line sent is the weapon shown" do
    grom = @grom_token.character
    grom.inventory_items.find_by!(name: "Hache").update!(description: "Affûtée")

    assert_equal ["Hache", "Arc court"], grom.reload.equipped_items.map(&:name)
    assert_equal "Arc court", CharacterSheets::WeaponAttacks.new(grom).call[1]["name"]
  end

  test "the advantage chosen and the disadvantage of a long range cancel out: one die" do
    give_the_table_advantage
    start_the_turns

    TurnAttacks::WeaponAttack.new(@grom_token, 1, @far_goblin.id, random: FixedDice.new(18, 3))
                             .with_choices(choices(mode_key: "advantage")).call

    line = @game_table.chat_messages.last
    assert_equal [18 + 2, nil], line.event_params.values_at("to_hit", "mode")
  end

  test "with advantage, the highest of two dice decides" do
    give_the_table_advantage
    start_the_turns

    TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(4, 15, 5))
                             .with_choices(choices(mode_key: "advantage")).call

    line = @game_table.chat_messages.last
    assert_equal ["weapon_attack_hit", 15 + 3], [line.event_key, line.event_params["to_hit"]]
  end

  test "a mode the template does not declare is refused" do
    start_the_turns

    assert_raises(TurnAttacks::WeaponAttack::Refused) do
      TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id).with_choices(choices(mode_key: "triple")).call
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

  test "a bonus of the situation is added to the d20 and said in the feed; a bonus out of its range is refused" do
    start_the_turns

    TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(7, 4))
                             .with_choices(choices(situational_bonus: "2")).call # 7 + 3 + 2 = 12, the goblin's AC

    line = @game_table.chat_messages.last
    assert_equal ["weapon_attack_hit", 12, 2],
                 [line.event_key, *line.event_params.values_at("to_hit", "situational_bonus")]
    I18n.with_locale(:fr) do
      assert_includes ApplicationController.helpers.chat_event_text(line), "12 (bonus +2), touché"
    end
    [{ situational_bonus: "11" }, { situational_bonus: "deux" }, { bonus_die: "+1d20" }].each do |chosen|
      assert_raises(TurnAttacks::WeaponAttack::Refused) { choices(**chosen) }
    end
  end

  test "the die of a blessing is added to the d20, the die of a bane taken away, rolled by the server" do
    start_the_turns

    attack(FixedDice.new(6, 3, 4), bonus_die: "+1d4") # 6 + 3 + 3 = 12: hit, then 4 + 3 damage
    assert_equal ["weapon_attack_hit", 7], last_outcome
    line = @game_table.chat_messages.last
    assert_equal [12, { "notation" => "+1d4", "total" => 3 }], line.event_params.values_at("to_hit", "bonus_die")
    I18n.with_locale(:fr) do
      assert_includes ApplicationController.helpers.chat_event_text(line), "12 (+1d4 : 3), touché"
    end

    attack(FixedDice.new(10, 2), bonus_die: "-1d4") # 10 + 3 - 2 = 11
    assert_equal ["weapon_attack_missed", 0], last_outcome
    assert_equal 11, @game_table.chat_messages.last.event_params["to_hit"]
  end

  test "a hit leaves its dice of damage to the player, who cannot close the window before rolling them" do
    start_the_turns
    line = TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(9)).call.chat_message
    assert_equal [true, "1d8+3 tranchants"], line.event_params.values_at("damage_pending", "damage_notation")
    assert_equal 10, @goblin.reload.hit_points["current"]
    I18n.with_locale(:fr) do
      assert_includes ApplicationController.helpers.chat_event_text(line), "touché. Dégâts à lancer…"
    end

    player_window = render_the_roll_window(line, game_master: false)
    assert_includes player_window.text, "Dégâts : 1d8+3 tranchants"
    assert player_window.at_css("form[action$='/weapon_damage'] button", text: "Lancer les dégâts")
    assert_not player_window.at_css("[aria-label=Fermer]"), "no cross before the damage"
    assert_not_includes player_window.to_html, "creature-attack-roll#close"
    game_master_window = render_the_roll_window(line, game_master: true)
    assert_not game_master_window.at_css("form"), "the game master waits for the dice of the player"
  end

  test "« Lancer les dégâts » takes them from the creature on the same line, once; never by someone else" do
    start_the_turns
    line = TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(9)).call.chat_message
    path = game_table_board_token_weapon_damage_path(@game_table, @grom_token)
    sign_in @game_master
    post path, params: { chat_message_id: line.id }, as: :turbo_stream
    assert_response :not_found

    sign_in @player
    table_streams = capture_turbo_stream_broadcasts(@game_table) do
      post path, params: { chat_message_id: line.id }, as: :turbo_stream
    end
    assert_response :ok
    params = line.reload.event_params
    assert_nil params["damage_pending"]
    remaining = [10 - params["damage"], 0].max
    assert_equal remaining, @goblin.reload.hit_points["current"]
    assert_equal 10 - remaining, params["hit_points_taken"]
    assert_select "turbo-stream[target=#{CreatureAttacksHelper::ROLL_WINDOW_ID}]",
                  text: /Dégâts · Hache.*dégâts tranchants/m
    assert(table_streams.any? { |stream| stream["target"] == ActionView::RecordIdentifier.dom_id(line) })

    post path, params: { chat_message_id: line.id }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal remaining, @goblin.reload.hit_points["current"]
  end

  test "the room drawn again keeps « Lancer les dégâts » open for the player, never for the game master" do
    start_the_turns
    line = TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(9)).call.chat_message
    selector = "##{CreatureAttacksHelper::ROLL_WINDOW_ID} form[action$='/weapon_damage']"
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#{selector} input[name=chat_message_id][value=#{line.id}]"

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{CreatureAttacksHelper::ROLL_WINDOW_ID}:empty"

    TurnAttacks::WeaponDamage.new(@grom_token, line.id).call
    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{CreatureAttacksHelper::ROLL_WINDOW_ID}:empty"
  end

  test "« Tour suivant » of the game master rolls a damage left waiting: taken, the line closed, the window gone" do
    start_the_turns
    line = TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(9)).call.chat_message
    sign_in @game_master
    post game_table_next_turn_path(@game_table), params: { from: @game_table.turn_by_turn.current_board_token_id },
                                                 as: :turbo_stream

    params = line.reload.event_params
    assert_nil params["damage_pending"]
    assert_equal [10 - params["damage"], 0].max, @goblin.reload.hit_points["current"]
    assert_not TurnAttacks::WeaponDamage.waiting_for?(@grom_token)
    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{CreatureAttacksHelper::ROLL_WINDOW_ID}:empty"
  end

  test "a hit undone before its damage: nothing to roll any more" do
    start_the_turns
    line = TurnAttacks::WeaponAttack.new(@grom_token, 0, @goblin.id, random: FixedDice.new(9)).call.chat_message
    line.update!(undone_at: Time.current)

    assert_raises(TurnAttacks::WeaponDamage::Refused) { TurnAttacks::WeaponDamage.new(@grom_token, line.id).call }
    assert_equal 10, @goblin.reload.hit_points["current"]
  end

  test "the window of dice shows to the player and to the game master, the armour class to the game master only" do
    start_the_turns
    sign_in @player
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_select "input[name=situational_bonus][value='0'][min='-10'][max='10']"
    assert_select "input[type=radio][name=bonus_die][value='+1d4']"

    game_master_streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post game_table_board_token_weapon_attack_path(@game_table, @grom_token),
           params: { line: 0, target: @goblin.id, situational_bonus: "1", bonus_die: "+1d4" }, as: :turbo_stream
    end

    assert_select "turbo-stream[target=#{CreatureAttacksHelper::ROLL_WINDOW_ID}]" do
      assert_select "[data-controller=creature-attack-roll]", text: /Hache.*contre Gobelin.*de bonus.*\+1d4 : \d/m
      assert_select "p", text: /contre une CA/, count: 0
    end
    window = game_master_streams.find { |stream| stream["target"] == CreatureAttacksHelper::ROLL_WINDOW_ID }
    assert_match(/contre une CA de 12/, window.to_html)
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

  def attack(dice, **chosen)
    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    roll_the_damage(TurnAttacks::WeaponAttack.new(@grom_token.reload, 0, @goblin.id, random: dice)
                                             .with_choices(choices(**chosen)).call, dice)
  end

  def render_the_roll_window(line, game_master:)
    partial = "game_tables/board_tokens/weapon_attacks/roll_window"
    html = I18n.with_locale(:fr) do
      ApplicationController.render(partial:, locals: { chat_message: line, game_master: })
    end
    Nokogiri::HTML.fragment(html)
  end

  def choices(**chosen)
    TurnAttacks::RollChoices.from(chosen)
  end

  def last_outcome
    line = @game_table.chat_messages.last
    [line.event_key, line.event_params["damage"]]
  end
end
