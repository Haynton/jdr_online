require "test_helper"

# Scenario 4, death and survival (Obsidian note « Scénarios de partie D&D »): Brunhild, a fighter of level 3, falls
# under the club of an ogre; Mirelle, a cleric, and a potion of healing bring her back. A rule the server does not
# work out yet is skipped with its gap
class DeathAndSurvivalTest < ActionDispatch::IntegrationTest
  include RuleScenarioTable

  SCORES = { strength: 16, dexterity: 12, constitution: 14, intelligence: 10, wisdom: 14, charisma: 8 }.freeze

  setup do
    build_the_table(starting_level: 3)
    @player, @brunhild = add_hero("Brunhild", class_name: "Guerrier", subclass: "Champion", background: "Soldat",
                                              species: "Humain", scores: SCORES, items: %w[longsword chain-mail])
    _, @mirelle = add_hero("Mirelle", class_name: "Clerc", subclass: "Domaine de la Vie", background: "Acolyte",
                                      species: "Humain", scores: SCORES.merge(wisdom: 16), spell_keys: %w[healing-word])
    @ogre_token = place(creatures("ogre").sole, 11, 10)
    @brunhild_token = place(@brunhild, 10, 10)
    @mirelle_token = place(@mirelle, 9, 10)
  end

  test "S4.01 at 0 hit points, Brunhild falls unconscious" do
    knock_out

    assert_includes @brunhild.reload.conditions, "unconscious"
  end

  test "S4.01 bis healed above 0, Brunhild wakes up; a creature at 0 is defeated, never unconscious" do
    knock_out
    @brunhild.change_hit_points(3)
    @brunhild.save!
    assert_not_includes @brunhild.reload.conditions, "unconscious"

    ogre = @ogre_token.character
    ogre.change_hit_points(-ogre.hit_points["current"])
    ogre.save!
    assert_not_includes ogre.reload.conditions, "unconscious"
  end

  test "S4.01 ter a revived character (20 on a death save) wakes up" do
    knock_out
    @brunhild.take_death_save(20)
    @brunhild.save!

    assert_not_includes @brunhild.reload.conditions, "unconscious"
  end

  test "S4.02 a death save: 10 succeeds, 9 fails, 1 fails twice" do
    knock_out

    assert_equal %i[success failure critical_failure], [10, 9, 1].map { |roll| @brunhild.take_death_save(roll) }
    assert @brunhild.dead?
  end

  test "S4.03 the death save is asked at the start of the turn of the dying character" do
    skip "Gap: the death save waits for a click of the player or the game master"
    knock_out
    start_the_turns(@ogre_token, @brunhild_token, @mirelle_token)
    TurnByTurns::NextTurn.new(@game_table, random: FixedDice.new(*Array.new(20, 10))).call

    assert_operator @brunhild.reload.death_save_successes + @brunhild.death_save_failures, :>, 0
  end

  test "S4.04 the ogre hits Brunhild unconscious beside it: a critical hit, its 2d8 rolled twice" do
    knock_out
    start_the_turns(@ogre_token, @brunhild_token)
    creature_attack(@ogre_token, @brunhild_token, "hit", 12, 12)
    assert_match(/touché \(coup critique\)/, feed_text)

    creature_attack(@ogre_token, @brunhild_token, "damage", 1, 1, 1, 1)
    damage_line = @game_table.chat_messages.where(event_key: "creature_damage_dealt").last
    assert_equal "4d8+4", damage_line.event_params["notation"]
    assert_match(/dégâts 4d8\+4 \(coup critique\)/, feed_text(damage_line))
  end

  test "S4.04 bis a natural 20 of the ogre is critical, offers no Shield, and only its next damage is doubled" do
    start_the_turns(@ogre_token, @brunhild_token)
    creature_attack(@ogre_token, @brunhild_token, "hit", 20)
    assert last_line.event_params["critical"]
    assert_nil last_line.event_params["reaction"]

    creature_attack(@ogre_token, @brunhild_token, "damage", 1, 1, 1, 1)
    creature_attack(@ogre_token, @brunhild_token, "damage", 1, 1)
    assert_equal "2d8+4", last_line.event_params["notation"]
  end

  test "S4.04 ter after a critical hit, the damage of another attack of the ogre is not doubled" do
    start_the_turns(@ogre_token, @brunhild_token)
    creature_attack(@ogre_token, @brunhild_token, "hit", 20)
    other_attack = { "name" => "Coup de pied", "to_hit" => 6, "damage" => "1d6+4 contondants" }
    DiceRolls::CreatureAttackRecorder.new(@ogre_token, other_attack, "damage", random: FixedDice.new(1)).call

    assert_equal "1d6+4", last_line.event_params["notation"]
  end

  test "S4.05 a hit taken at 0 hit points is a failure, a critical hit two" do
    knock_out
    wound(@brunhild, 3)
    assert_equal 1, @brunhild.reload.death_save_failures

    start_the_turns(@ogre_token, @brunhild_token)
    creature_attack(@ogre_token, @brunhild_token, "hit", 12, 12)
    creature_attack(@ogre_token, @brunhild_token, "damage", 1, 1, 1, 1)
    assert_equal 3, @brunhild.reload.death_save_failures
  end

  test "S4.05 bis a critical hit at 0 that the temporary hit points take whole counts no failure" do
    knock_out
    @brunhild.give_temporary_hit_points(50)
    @brunhild.save!
    start_the_turns(@ogre_token, @brunhild_token)
    creature_attack(@ogre_token, @brunhild_token, "hit", 12, 12)
    creature_attack(@ogre_token, @brunhild_token, "damage", 1, 1, 1, 1)

    assert_equal 0, @brunhild.reload.death_save_failures
  end

  test "S4.06 what is left of a hit after 0 that reaches the maximum kills at once" do
    wound(@brunhild, @brunhild.hit_points["current"] + @brunhild.hit_points["max"])

    assert @brunhild.reload.dead?
  end

  test "S4.07 Healing Word brings Brunhild back from 0 hit points" do
    knock_out
    start_the_turns(@mirelle_token, @brunhild_token)
    TurnSpells::Cast.new(@mirelle_token, "healing-word", "1").healing([@brunhild.id]).call

    assert_operator current_hit_points(@brunhild), :>, 0
    assert_not_includes @brunhild.conditions, "unconscious"
  end

  test "S4.07 bis Healing Word undone, Brunhild is back at 0 with her death saving throws" do
    knock_out
    @brunhild.take_death_save(12)
    @brunhild.take_death_save(5)
    @brunhild.take_death_save(4)
    @brunhild.save!
    start_the_turns(@mirelle_token, @brunhild_token)
    TurnSpells::Cast.new(@mirelle_token, "healing-word", "1").healing([@brunhild.id]).call
    assert_equal [0, 0], [@brunhild.reload.death_save_successes, @brunhild.death_save_failures]

    FeedUndos.of(last_line).new(last_line).call
    @brunhild.reload
    assert_equal [0, 1, 2], [@brunhild.hit_points["current"], @brunhild.death_save_successes,
                             @brunhild.death_save_failures]
    assert_includes @brunhild.conditions, "unconscious"
  end

  test "S4.08 ter a potion drunk at 0 then undone gives back the failures it cleared" do
    potion = give(@brunhild, "potion-of-healing")
    knock_out
    @brunhild.take_death_save(5)
    @brunhild.save!
    start_the_turns(@brunhild_token, @ogre_token)
    TurnItems::Use.new(@brunhild_token, potion.id, random: FixedDice.new(3, 1)).call
    FeedUndos.of(last_line).new(last_line).call

    assert_equal 1, @brunhild.reload.death_save_failures
  end

  test "S4.09 a hit die spent in the feed: the room opens, its line says the hit points given back" do
    ChatMessage.record_event(@game_table, :hit_die_spent, character: "Brunhild", sides: 10, roll: 6, modifier: "+2",
                                                          healed: 8)
    sign_in @player
    get game_table_path(@game_table)

    assert_response :success
    assert_equal "Brunhild dépense un dé de vie (d10) : 6 +2 → 8 PV rendus.", feed_text
  end

  test "S4.08 a potion of healing drunk with the bonus action gives back 2d4 + 2" do
    potion = give(@brunhild, "potion-of-healing")
    wound(@brunhild, 10)
    start_the_turns(@brunhild_token, @ogre_token)
    TurnItems::Use.new(@brunhild_token, potion.id, random: FixedDice.new(3, 1)).call

    assert_includes @brunhild_token.reload.turn_actions_spent, "bonus_action"
    assert_equal @brunhild.hit_points["max"] - 4, current_hit_points(@brunhild)
    assert_equal "Brunhild utilise Potion de soins : Brunhild récupère 6 PV (2d4+2)", feed_text
  end

  test "S4.08 bis the potion undone from the feed: its hit points are taken back, the potion is back in the bag" do
    potion = give(@brunhild, "potion-of-healing")
    wound(@brunhild, 10)
    start_the_turns(@brunhild_token, @ogre_token)
    TurnItems::Use.new(@brunhild_token, potion.id, random: FixedDice.new(3, 1)).call
    FeedUndos.of(last_line).new(last_line).call

    assert_equal @brunhild.hit_points["max"] - 10, current_hit_points(@brunhild)
    assert_equal 1, @brunhild.inventory_items.where(key: "potion-of-healing").sum(:quantity)
  end

  test "S4.09 dying, Brunhild keeps her turn; dead after three failures, she leaves the order" do
    knock_out
    start_the_turns(@ogre_token, @brunhild_token, @mirelle_token)
    assert_not_nil @brunhild_token.reload.turn_position

    3.times { @brunhild.take_death_save(2) }
    @brunhild.save!

    assert @brunhild.dead?
    assert_nil @brunhild_token.reload.turn_position
  end

  test "S4.10 exhaustion 6 kills" do
    skip "Gap: the sixth level of exhaustion does not kill"
    @brunhild.add_condition("exhaustion")
    5.times { @brunhild.change_condition_level("exhaustion", 1) }
    @brunhild.save!

    assert @brunhild.reload.dead?
  end

  private

  def knock_out = wound(@brunhild, @brunhild.hit_points["current"])
end
