require "test_helper"

# « Cible » above the attacks of a creature on its quick sheet (decision of Anthony, 4 December): the game master
# chooses a character of the players before « Toucher », and the server compares the roll to its armour class
# (TurnAttacks::CreatureTargets, DiceRolls::CreatureAttackRecorder, GameTables::BoardTokens::AttackRollsController)
class CreatureAttackTargetsTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  ATTACKS = [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" }].freeze

  setup do
    build_the_table
    give_grom_an_armour_class
    @goblin.update!(sheet: @goblin.sheet.merge("attacks" => ATTACKS))
    @attack = ATTACKS.first
    sign_in @game_master
  end

  test "the quick sheet lists the characters of the players, nearest first, with their distance" do
    targets = TurnAttacks::CreatureTargets.new(@goblin).call

    assert_equal([[@grom_token, 1.5]], targets.map { |target| [target.token, target.distance] })
    assert_equal 12, targets.first.armor_class

    get game_table_path(@game_table)
    assert_select "select#creature-attack-target-#{@goblin.id} option[value='#{@grom_token.id}']", text: "Grom · 1,5 m"
    assert_select "form[action$='/attack_roll'] input[name=target]"
  end

  test "on its turn, the card of the game master has its hit points and « Attaquer », which opens its window" do
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)

    get game_table_path(@game_table)

    assert_select "#game-room-turn-card" do
      assert_select "#token-#{@goblin.id}-hit-points"
      assert_select "a[aria-label=Attaquer][href='#{new_game_table_board_token_attack_roll_path(@game_table, @goblin)}']"
    end
    # Once in the page: its quick sheet leaves out what the card shows
    assert_select "#token-#{@goblin.id}-hit-points", count: 1
    assert_select "#creature-attack-target-#{@goblin.id}", count: 0
  end

  test "the window « Attaquer »: its attacks, then the characters of the players, the nearest chosen" do
    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)

    assert_response :ok
    assert_select "label", text: /Cimeterre \+4/
    assert_select "input[name=attack][value='0'][checked][data-damage=true]"
    assert_select "input[name=target][value='#{@grom_token.id}'][checked]"
    assert_select "label", text: /Grom\s+1,5 m/
    assert_select "button[name=part][value=hit]", text: /Toucher/
    assert_select "button[name=part][value=damage]", text: "Dégâts"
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
    line = @game_table.chat_messages.last
    assert_includes %w[creature_attack_hit creature_attack_missed], line.event_key
    assert_equal ["Grom", @grom_token.id, 12], line.event_params.values_at("target", "target_token_id", "armor_class")
    assert line.game_master_only?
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
