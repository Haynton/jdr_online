require "test_helper"

# Scenario 1, the goblin ambush (Obsidian note « Scénarios de partie D&D »): Brunhild, a human fighter of level 3
# (Strength 16, Dexterity 14), long sword, longbow, chain mail and shield, against three goblin warriors. A rule the
# server does not work out yet is skipped with its gap: its fix takes the skip away
class GoblinAmbushTest < ActionDispatch::IntegrationTest
  include RuleScenarioTable

  setup do
    build_the_table(starting_level: 3)
    @player, @brunhild = add_hero("Brunhild", class_name: "Guerrier", subclass: "Champion", background: "Soldat",
                                              species: "Humain", items: %w[longsword longbow chain-mail shield],
                                              scores: { strength: 16, dexterity: 14, constitution: 14,
                                                        intelligence: 10, wisdom: 12, charisma: 8 })
    @arrows = give(@brunhild, "arrows", quantity: 20)
    @goblins = creatures("goblin-warrior", quantity: 3)
    @brunhild_token = place(@brunhild, 10, 10)
    @goblin_tokens = [place(@goblins[0], 11, 10, number: 1), place(@goblins[1], 20, 10, number: 2),
                      place(@goblins[2], 21, 10, number: 3)]
  end

  test "S1.01 the initiative of a goblin is a d20 and its Dexterity modifier" do
    TurnByTurns::Starter.new(@game_table, with_initiative: true, random: FixedDice.new(*Array.new(3, 10))).call

    assert_equal [12, 12, 12], @goblin_tokens.map { |token| token.reload.initiative }
  end

  test "S1.02 chain mail and a shield make an armour class of 18" do
    assert_equal 18, @brunhild.computed_sheet_values[:values]["armor_class"].to_i
  end

  test "S1.03 the long sword hits at +5 (Strength +3, proficiency +2) for 1d8+3" do
    line = CharacterSheets::WeaponAttacks.new(@brunhild).call[weapon_line(@brunhild, "Épée longue")]

    assert_equal 5, line["to_hit"]
    assert_match(/\A1d8\+3/, line["damage"])
  end

  test "S1.04 a total that reaches the armour class hits, and its damage is taken" do
    start_the_turns(@brunhild_token, *@goblin_tokens)
    weapon_attack(@brunhild_token, "Épée longue", @goblin_tokens[0], 10, 5)

    assert_equal 2, current_hit_points(@goblins[0])
  end

  test "S1.05 a 20 doubles the dice, and the goblin defeated leaves the order" do
    start_the_turns(@brunhild_token, *@goblin_tokens)
    weapon_attack(@brunhild_token, "Épée longue", @goblin_tokens[0], 20, 4, 6)

    assert @goblins[0].reload.defeated?
    assert_nil @goblin_tokens[0].reload.turn_position
  end

  test "S1.06 a Champion scores a critical hit on a 19" do
    skip "Gap: Improved Critical of the Champion is not worked out"
    start_the_turns(@brunhild_token, *@goblin_tokens)
    weapon_attack(@brunhild_token, "Épée longue", @goblin_tokens[0], 19, 4, 6)

    assert_equal "weapon_attack_critical", last_line.event_key
  end

  test "S1.07 a ranged attack with an enemy within reach has disadvantage" do
    skip "Gap: an enemy beside the shooter gives no disadvantage"
    start_the_turns(@brunhild_token, *@goblin_tokens)
    weapon_attack(@brunhild_token, "Arc long", @goblin_tokens[1], 15, 3, 4)

    assert_match(/désavantage/i, feed_text)
  end

  test "S1.08 an arrow shot leaves the quiver" do
    skip "Gap: the ammunition of a ranged weapon is not counted"
    @goblin_tokens[0].update!(column: 0, row: 0)
    start_the_turns(@brunhild_token, *@goblin_tokens)
    weapon_attack(@brunhild_token, "Arc long", @goblin_tokens[1], 15, 3)

    assert_equal 19, @arrows.reload.quantity
  end

  test "S1.09 a goblin hits Brunhild: 14 against 18 misses, 18 hits and its damage is taken" do
    start_the_turns(@goblin_tokens[0], @brunhild_token)
    creature_attack(@goblin_tokens[0], @brunhild_token, "hit", 10)
    assert_equal "creature_attack_missed", last_line.event_key

    before = current_hit_points(@brunhild)
    creature_attack(@goblin_tokens[0], @brunhild_token, "hit", 14)
    creature_attack(@goblin_tokens[0], @brunhild_token, "damage", 4)

    assert_equal before - 6, current_hit_points(@brunhild)
  end

  test "S1.09 bis a hell hound's bite deals its fire with its piercing damage, both doubled by a critical hit" do
    hound = place(creatures("hell-hound").first, 11, 11, number: 4)
    start_the_turns(hound, @brunhild_token)
    before = current_hit_points(@brunhild)
    creature_attack(hound, @brunhild_token, "damage", 5, 4)

    assert_equal before - 12, current_hit_points(@brunhild)
    assert_includes feed_text, "1d8+3 + 1d6 : 12 (8 perforants + 4 feu)"

    creature_attack(hound, @brunhild_token, "hit", 20)
    creature_attack(hound, @brunhild_token, "damage", 1, 1, 1, 1)
    assert_equal "2d8+3 + 2d6", last_line.event_params["notation"]
    assert_equal before - 19, current_hit_points(@brunhild)
  end

  test "S1.09 ter undone, both damages of the bite come back" do
    hound = place(creatures("hell-hound").first, 11, 11, number: 4)
    start_the_turns(hound, @brunhild_token)
    before = current_hit_points(@brunhild)
    line = creature_attack(hound, @brunhild_token, "damage", 5, 4)
    FeedUndos.of(line).new(line).call

    assert_equal before, current_hit_points(@brunhild)
  end

  test "S1.13 a breath of 4d6 fire: a failed Dexterity save takes it all, and the game master gives it back" do
    before = current_hit_points(@brunhild)
    request = ask_a_breath(participation_ids: [@brunhild.participation_id])
    # The follow-up of the game master says what is at stake
    I18n.with_locale(:fr) do
      assert_includes ApplicationController.helpers.roll_request_details(request), "4d6 feu, moitié sur une réussite"
    end
    answer_the_breath(request, 3, 6, 6, 6, 6)

    assert_equal before - 24, current_hit_points(@brunhild)
    assert_equal %w[save_damage_rolled save_damage_failed],
                 @game_table.chat_messages.where(event_key: %w[save_damage_rolled save_damage_failed]).pluck(:event_key)
    assert_includes feed_text, "Brunhild rate son jet et perd <strong>24</strong> PV"
    FeedUndos.of(last_line).new(last_line).call
    assert_equal before, current_hit_points(@brunhild)
  end

  test "S1.13 bis a successful save takes half, the damage dealt once when the last one rolls" do
    before = current_hit_points(@brunhild)
    request = ask_a_breath(participation_ids: [@brunhild.participation_id], character_ids: [@goblins[0].id])
    goblin_answer = request.answers.find(&:creature?)
    goblin_before = current_hit_points(@goblins[0])
    answer_the_breath(request, 18, 6, 6, 6, 6)

    assert_equal before - 12, current_hit_points(@brunhild)
    goblin_loss = goblin_answer.reload.outcome == :failure ? 24 : 12
    assert_equal [goblin_before - goblin_loss, 0].max, @goblin_tokens[0].reload.hit_points["current"]
    assert_equal 1, @game_table.chat_messages.where(event_key: "save_damage_rolled").count
  end

  test "S1.13 quater closed before everyone rolled, the damage goes to those who rolled alone" do
    before = current_hit_points(@brunhild)
    request = ask_a_breath(participation_ids: [@brunhild.participation_id], character_ids: [@goblins[0].id])
    assert_equal 0, @game_table.chat_messages.where(event_key: "save_damage_rolled").count

    RollRequests::Closer.new(@game_table.participations.game_master.first, request).call
    assert_equal 1, @game_table.chat_messages.where(event_key: "save_damage_rolled").count
    assert_equal before, current_hit_points(@brunhild)
    assert_operator @goblin_tokens[0].reload.hit_points["current"], :<, @goblins[0].hit_points["max"]
  end

  test "S1.13 ter a damage without a difficulty is refused" do
    assert_raises(RollRequests::Sender::InvalidRequest) do
      ask_a_breath(participation_ids: [@brunhild.participation_id], difficulty: nil)
    end
  end

  test "S1.10 walking away from a goblin within reach offers its attack of opportunity" do
    skip "Gap: leaving the reach of an enemy offers nothing to the game master"
    start_the_turns(@brunhild_token, *@goblin_tokens)
    sign_in @player
    patch game_table_board_token_move_path(@game_table, @brunhild_token), params: { column: 7, row: 10 },
                                                                          as: :turbo_stream

    assert(@game_table.chat_messages.any? { |line| feed_text(line) =~ /opportunité/i })
  end

  test "S1.11 Second Wind gives back 1d10 and the level in hit points, for its bonus action and a use" do
    wound(@brunhild, 15)
    start_the_turns(@brunhild_token, *@goblin_tokens)
    GeneralActions::Take.new(@brunhild_token, "second_wind", random: FixedDice.new(6)).call

    assert_equal @brunhild.hit_points["max"] - 15 + 6 + 3, current_hit_points(@brunhild)
    assert_includes @brunhild_token.reload.turn_actions_spent, "bonus_action"
    assert_equal 1, @brunhild.reload.resource("second_wind").used
    assert_equal "general_action_healed", last_line.event_key
  end

  test "S1.11 undone, Second Wind takes its hit points, its use and its bonus action back" do
    wound(@brunhild, 15)
    start_the_turns(@brunhild_token, *@goblin_tokens)
    GeneralActions::Take.new(@brunhild_token, "second_wind", random: FixedDice.new(6)).call
    FeedUndos.of(last_line).new(last_line).call

    assert_equal @brunhild.hit_points["max"] - 15, current_hit_points(@brunhild)
    assert_equal 0, @brunhild.reload.resource("second_wind").used
    assert_empty @brunhild_token.reload.turn_actions_spent
  end

  test "S1.11 bis undone on a later turn, Second Wind still takes its hit points and gives its use back" do
    wound(@brunhild, 15)
    start_the_turns(@brunhild_token, *@goblin_tokens)
    GeneralActions::Take.new(@brunhild_token, "second_wind", random: FixedDice.new(6)).call
    line = last_line
    pass_the_turns_until_hers
    FeedUndos.of(line).new(line).call

    assert_equal @brunhild.hit_points["max"] - 15, current_hit_points(@brunhild)
    assert_equal 0, @brunhild.reload.resource("second_wind").used
  end

  test "S1.12 Action Surge gives one more action on this turn, without spending one" do
    start_the_turns(@brunhild_token, *@goblin_tokens)
    weapon_attack(@brunhild_token, "Épée longue", @goblin_tokens[0], 2)
    assert @brunhild_token.reload.turn_action_spent?("action")

    GeneralActions::Take.new(@brunhild_token, "action_surge").call

    assert_not @brunhild_token.reload.turn_action_spent?("action")
    assert_equal %w[action], @brunhild_token.extra_turn_actions
    gems = ApplicationController.helpers.player_turn_reserve_gems(@brunhild_token, "action")
    assert_equal [true, false], gems.map { |gem| gem.include?("bg-brass") }, "two diamonds: one left, one used"
    weapon_attack(@brunhild_token, "Épée longue", @goblin_tokens[0], 2)
    assert @brunhild_token.reload.turn_action_spent?("action")
    assert_equal 0, @brunhild.reload.resource("action_surge").left
  end

  test "S1.12 a second Action Surge is refused once its use is spent, and the gained action ends with the turn" do
    start_the_turns(@brunhild_token, *@goblin_tokens)
    GeneralActions::Take.new(@brunhild_token, "action_surge").call

    assert_raises(GeneralActions::Take::Refused) { GeneralActions::Take.new(@brunhild_token.reload, "action_surge").call }
    give_the_turn_to(@goblin_tokens[0])
    give_the_turn_to(@brunhild_token)
    assert_empty @brunhild_token.reload.extra_turn_actions
  end

  test "S1.12 undone on its turn, Action Surge takes the gained action back and gives its use back" do
    start_the_turns(@brunhild_token, *@goblin_tokens)
    GeneralActions::Take.new(@brunhild_token, "action_surge").call
    assert FeedUndos.offered?(last_line)
    FeedUndos.of(last_line).new(last_line).call

    assert_empty @brunhild_token.reload.extra_turn_actions
    assert_equal 0, @brunhild.reload.resource("action_surge").used
  end

  private

  def ask_a_breath(difficulty: 15, **asked)
    game_master = @game_table.participations.game_master.first
    RollRequests::Sender.new(game_master, field_key: "dexterity_save", difficulty:, damage: "4d6 feu",
                                          half_on_success: "1", **asked).call
  end

  def answer_the_breath(request, *faces)
    answer = request.answers.find { |candidate| !candidate.creature? }
    RollRequests::AnswerRoller.new(answer.participation, answer, random: FixedDice.new(*faces)).call
  end

  # Round after round until her own turn starts again: what was spent on the turn before is fresh
  def pass_the_turns_until_hers
    loop do
      TurnByTurns::NextTurn.new(@game_table).call
      break if @game_table.turn_by_turn.reload.current_board_token_id == @brunhild_token.id
    end
  end
end
