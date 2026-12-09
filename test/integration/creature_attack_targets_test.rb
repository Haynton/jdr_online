require "test_helper"

# The target of an attack of a creature (decision of Anthony, 4 December): the game master chooses a character of the
# players before « Toucher », in the window « Attaquer » of the card of its turn, and the server compares the roll to
# its armour class (TurnAttacks::CreatureTargets, DiceRolls::CreatureAttackRecorder,
# GameTables::BoardTokens::AttackRollsController). Its quick sheet lists its attacks, to read only (5 December)
class CreatureAttackTargetsTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  ATTACKS = [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" }].freeze

  setup do
    build_the_table
    give_grom_an_armour_class
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => ATTACKS))
    @attack = ATTACKS.first
    sign_in @game_master
  end

  test "the characters of the players, nearest first, with their distance; the quick sheet only reads the attacks" do
    targets = TurnAttacks::CreatureTargets.new(@goblin).call

    assert_equal([[@grom_token, 1.5]], targets.map { |target| [target.token, target.distance] })
    assert_equal 12, targets.first.armor_class

    get edit_game_table_npc_path(@game_table, @goblin.character, place: "token-#{@goblin.id}"),
        headers: { "Turbo-Frame" => GameTables::NpcDialogHelper::NPC_FRAME }
    assert_select "#npc-window-panel-in_play li", text: /Cimeterre \+4/
    assert_select "#npc-window-panel-in_play form[action$='/attack_roll']", count: 0
  end

  test "on its turn, its card has « Attaquer », which opens the window of all its attacks, and its hit points" do
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)

    get game_table_board_token_action_window_path(@game_table, @goblin)

    assert_select "turbo-frame##{ActionWindowsHelper::FRAME}" do
      assert_select "#turn-card-stats-#{@goblin.id} dd", text: @goblin.hit_points["current"].to_s
      assert_select "form[action$='/hit_points']", count: 0
      attack_window = new_game_table_board_token_attack_roll_path(@game_table, @goblin)
      assert_select "#action-window-verbs-#{@goblin.id} a[href='#{attack_window}']", text: "Attaquer"
    end
  end

  test "the window « Attaquer »: its attacks, the target clicked on the board (no list), « Toucher » alone" do
    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)

    assert_response :ok
    assert_select "label", text: /Cimeterre \+4/
    assert_select "input[name=attack][value='0'][checked]"
    assert_select "[data-turn-attack-form-target=step]", text: "Cliquez sur le plateau un personnage allumé."
    assert_select "input[name=target][value='#{@grom_token.id}']:not([checked])"
    assert_select "label.hidden", text: /Grom\s+1,5 m/
    assert_select "button[name=part][value=hit][disabled]"
    assert_select "turbo-frame#turn-attack button[type=submit]", count: 1
    assert_select "button[name=part][value=hit]", text: /Toucher/
  end

  test "the attack of the tile clicked comes chosen, its targets open; an unknown one falls back on the first" do
    bow = { "name" => "Arc court", "to_hit" => 4, "damage" => "1d6+2 perforants", "range" => "24 m" }
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => [*ATTACKS, bow]))

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin, attack: 1)
    assert_select "input[name=attack][value='1'][checked]"
    assert_select "input[name=attack][value='0']:not([checked])"
    assert_select "fieldset[data-line='1'] input[name=target][value='#{@grom_token.id}']:not([disabled])"

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin, attack: 7)
    assert_select "input[name=attack][value='0'][checked]"
  end

  test "rolled from the window, it closes; the roll shows in its window of dice, then « Lancer les dégâts » there" do
    path = game_table_board_token_attack_roll_path(@game_table, @goblin)

    post path, params: { attack: 0, part: "hit", target: "", from: "window" }, as: :turbo_stream
    assert_select "turbo-stream[target=turn-attack] template turbo-frame[data-closes-dialog]"
    assert_select "turbo-stream[target=dice-roll-stage]", count: 0
    assert_select "turbo-stream[action=update][target=creature-attack-roll] template" do
      assert_select "section[role=dialog][data-creature-attack-roll-leaves-value=false]"
      assert_select "[data-dice-roll-animation-stays-value=true]"
      assert_select "input[name=attack][value='0']"
      assert_select "button[name=part][value=damage]", text: /Lancer les dégâts/
      assert_select "p", text: "Dégâts : 1d6+2 tranchants"
    end

    post path, params: { attack: 0, part: "damage", target: "", from: "window" }, as: :turbo_stream
    assert_select "turbo-stream[target=creature-attack-roll] template" do
      assert_select "section[data-creature-attack-roll-leaves-value=true]"
      assert_select "p[role=status]", text: /dégâts tranchants/
      assert_select "button[name=part]", count: 0
    end
  end

  test "rolled from the quick sheet, the window is left alone" do
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 0, part: "hit", target: "" }, as: :turbo_stream

    assert_select "turbo-stream[target=turn-attack]", count: 0
  end

  test "an attack that reaches nobody is greyed « Hors de portée »; the first one that reaches is chosen" do
    sword = { "name" => "Épée", "to_hit" => 4, "damage" => "1d8+2 tranchants", "reach" => 1.5 }
    bow = { "name" => "Arc", "to_hit" => 4, "damage" => "1d6+2 perforants", "range" => "24/96" }
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => [sword, bow]))
    @grom_token.update!(column: 5, row: 1)

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)

    assert_select "input[name=attack][value='0'][disabled]"
    assert_select "label", text: /Épée.*Hors de portée/m
    assert_select "input[name=attack][value='1'][checked]:not([disabled])"
  end

  test "a player gets no window « Attaquer » of a creature" do
    sign_in @player

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)

    assert_response :not_found
  end

  test "a roll that reaches the armour class hits, one under it misses; a 20 always hits, a 1 never" do
    line = roll_against_grom(8)
    assert_equal ["creature_attack_hit", 12, 12], [line.event_key, *line.event_params.values_at("total", "armor_class")]
    assert_equal "creature_attack_missed", roll_against_grom(7).event_key
    assert_equal "creature_attack_hit", roll_against_grom(20).event_key
    @grom_token.character.update!(sheet: @grom_token.character.sheet.merge("armor_class" => 30))
    assert_equal "creature_attack_missed", roll_against_grom(1).event_key
  end

  test "the line names the target, for the game master alone" do
    post game_table_board_token_attack_roll_path(@game_table, @goblin), params: { attack: 0, part: "hit",
                                                                                  target: @grom_token.id }

    assert_response :ok
    line = @game_table.chat_messages.find_by!(event_key: %w[creature_attack_hit creature_attack_missed])
    assert_equal ["Grom", @grom_token.id, 12], line.event_params.values_at("target", "target_token_id", "armor_class")
    assert line.game_master_only?
    # A miss is told to the table at once, without its dice; a hit waits for its damage
    told = @game_table.chat_messages.where(event_key: TurnAttacks::CreatureAttackTold::MISSED)
    assert_equal (line.event_key == "creature_attack_missed" ? 1 : 0), told.count
    assert(told.none?(&:game_master_only?))
  end

  test "no target: the roll alone; a creature or a token off the list is not found" do
    post game_table_board_token_attack_roll_path(@game_table, @goblin), params: { attack: 0, part: "hit", target: "" }
    assert_equal "creature_attack_rolled", @game_table.chat_messages.last.event_key

    post game_table_board_token_attack_roll_path(@game_table, @goblin), params: { attack: 0, part: "hit",
                                                                                  target: @far_goblin.id }
    assert_response :not_found
  end

  private

  def give_grom_an_armour_class
    fields = CHARACTER_FIELDS["fields"] + [{ "key" => "armor_class", "label" => "CA", "type" => "number",
                                             "game_room" => ["defense"] }]
    character_fields = CHARACTER_FIELDS.merge("fields" => fields)
    @game_table.update!(template_snapshot: { "character_fields" => character_fields,
                                             "npc_fields" => npc_fields_with_attacks })
    grom = @grom_token.character
    grom.update!(sheet: grom.sheet.merge("armor_class" => 12))
  end

  def npc_fields_with_attacks
    { "fields" => NPC_FIELDS["fields"] + [{ "key" => "attacks", "label" => "Attaques", "type" => "attacks" }] }
  end

  # The d20 gives the face asked; the cimeterre adds 4
  def roll_against_grom(face)
    target = TurnAttacks::CreatureTargets.new(@goblin).find(@grom_token.id)
    DiceRolls::CreatureAttackRecorder.new(@goblin, @attack, "hit", target:, random: FixedDice.new(face)).call
  end
end
