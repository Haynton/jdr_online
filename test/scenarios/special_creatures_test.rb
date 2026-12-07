require "test_helper"

# Scenario 6, the special creatures (Obsidian note « Scénarios de partie D&D »): Brunhild, a fighter of level 5 with
# a mace, against skeletons, a zombie, a troll and red dragons. A rule the server does not work out yet is skipped
# with its gap
class SpecialCreaturesTest < ActionDispatch::IntegrationTest
  include RuleScenarioTable

  setup do
    build_the_table(starting_level: 5)
    _, @brunhild = add_hero("Brunhild", class_name: "Guerrier", subclass: "Champion", background: "Soldat",
                                        species: "Humain", items: %w[mace chain-mail],
                                        scores: { strength: 16, dexterity: 14, constitution: 14, intelligence: 10,
                                                  wisdom: 12, charisma: 8 })
    @brunhild_token = place(@brunhild, 10, 10)
  end

  test "S6.01 a skeleton is vulnerable to bludgeoning: the mace deals double" do
    skeleton_token = place(creatures("skeleton").sole, 11, 10)
    start_the_turns(@brunhild_token, skeleton_token)
    weapon_attack(@brunhild_token, "Masse d'armes", skeleton_token, 15, 3)

    assert_equal 1, current_hit_points(skeleton_token.character)
  end

  test "S6.02 a zombie immune to poison cannot be poisoned" do
    skip "Gap: the condition immunities of a creature are not read"
    zombie = creatures("zombie").sole
    sign_in @game_master
    post game_table_npc_conditions_path(@game_table, zombie), params: { key: "poisoned" }

    assert_not_includes zombie.reload.conditions, "poisoned"
  end

  test "S6.03 Undead Fortitude: a zombie at 0 makes a Constitution save to stay at 1" do
    skip "Gap: the traits of a creature are text"
    zombie_token = place(creatures("zombie").sole, 11, 10)
    start_the_turns(@brunhild_token, zombie_token)
    weapon_attack(@brunhild_token, "Masse d'armes", zombie_token, 15, 6, 20)

    assert_not zombie_token.character.reload.defeated?
  end

  test "S6.04 the troll regains 15 hit points at the start of its turn" do
    skip "Gap: the traits of a creature are text"
    troll = creatures("troll").sole
    troll.update!(sheet: troll.sheet.merge("hp" => { "current" => 50, "max" => 94 }))
    start_the_turns(@brunhild_token, place(troll, 15, 15))
    TurnByTurns::NextTurn.new(@game_table, random: FixedDice.new(*Array.new(20, 10))).call

    assert_equal 65, current_hit_points(troll)
  end

  test "S6.05 the troll makes three attacks for one action" do
    troll_token = place(creatures("troll").sole, 11, 10)
    start_the_turns(troll_token, @brunhild_token)
    sign_in @game_master
    3.times do
      post game_table_board_token_attack_roll_path(@game_table, troll_token),
           params: { part: "hit", attack: 0, target: @brunhild_token.id, from: "window" }, as: :turbo_stream
      assert_response :success
    end

    assert_equal 3, @game_table.chat_messages.where("event_key LIKE 'creature_attack_%'").count
  end

  test "S6.06 the breath of the young red dragon is an attack with its save" do
    skip "Gap: a breath is text"
    names = creatures("young-red-dragon").sole.sheet["attacks"].pluck("name")

    assert(names.any? { |name| name.start_with?("Souffle") })
  end

  test "S6.07 a large troll takes 2 × 2 cells" do
    skip "Gap: every token takes one cell"
    place(creatures("troll").sole, 15, 15)

    assert_raises(ActiveRecord::RecordInvalid) { place(creatures("skeleton").sole, 16, 16) }
  end
end
