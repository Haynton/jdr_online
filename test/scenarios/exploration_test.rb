require "test_helper"

# Scenario 5, exploration and rest (Obsidian note « Scénarios de partie D&D »): Pip, a halfling rogue of level 3, and
# Mirelle, a cleric, search a corridor with a hidden collapsing roof, then rest. A rule the server does not work out
# yet is skipped with its gap
class ExplorationTest < ActionDispatch::IntegrationTest
  include RuleScenarioTable

  SCORES = { strength: 8, dexterity: 16, constitution: 14, intelligence: 12, wisdom: 14, charisma: 10 }.freeze

  setup do
    build_the_table(starting_level: 3)
    @pip_player, @pip = add_hero("Pip", class_name: "Roublard", subclass: "Voleur", background: "Criminel",
                                        species: "Halfelin", size: "Petite", scores: SCORES, items: %w[rapier])
    _, @mirelle = add_hero("Mirelle", class_name: "Clerc", subclass: "Domaine de la Vie", background: "Acolyte",
                                      species: "Humain", scores: SCORES.merge(wisdom: 16), spell_keys: %w[healing-word])
    @pip_token = place(@pip, 2, 5)
    @mirelle_token = place(@mirelle, 2, 6)
    @hall.update!(layout: @hall.layout.merge("events" => [{ "key" => "collapsing_roof", "column" => 6, "row" => 5,
                                                            "hidden" => true }]))
  end

  test "S5.01 a group check: Perception asked of both players at once" do
    sign_in @game_master
    post game_table_roll_requests_path(@game_table), params: { roll_request: {
      field_key: "perception", difficulty: 15, participation_ids: @game_table.participations.player.ids
    } }, as: :turbo_stream

    assert_equal 2, @game_table.roll_requests.last.answers.count
  end

  test "S5.02 walking on the hidden trap tells the game master" do
    walk_pip_to(8)

    assert_equal "map_event_triggered", last_line.event_key
  end

  test "S5.03 the trap asks for its Dexterity save and takes its 2d10" do
    skip "Gap: the effect of a trap is text"
    walk_pip_to(8)

    assert @game_table.roll_requests.any? || current_hit_points(@pip) < @pip.hit_points["max"]
  end

  test "S5.04 a passive Perception of 14 spots the trap of DC 11 on the way" do
    skip "Gap: nothing compares the passive Perception with a hidden trap"
    walk_pip_to(5)

    assert(@game_table.chat_messages.any? { |line| feed_text(line) =~ /repère/i })
  end

  test "S5.05 a long rest gives back the hit points" do
    wound(@mirelle, 8)
    sign_in @game_master
    post long_rest_game_table_character_vital_path(@game_table, @mirelle), as: :turbo_stream

    assert_equal @mirelle.reload.hit_points["max"], @mirelle.hit_points["current"]
  end

  test "S5.06 a long rest takes away one level of exhaustion" do
    skip "Gap: a long rest leaves the exhaustion as it is"
    @mirelle.add_condition("exhaustion")
    @mirelle.change_condition_level("exhaustion", 1)
    @mirelle.save!
    sign_in @game_master
    post long_rest_game_table_character_vital_path(@game_table, @mirelle), as: :turbo_stream

    assert_equal 1, @mirelle.reload.condition_details.dig("exhaustion", "level")
  end

  test "S5.07 out of the turn by turn, Mirelle casts Healing Word on Pip" do
    wound(@pip, 12)
    TurnSpells::NarrationCast.new(@mirelle, "healing-word", "1").healing([@pip.id], random: FixedDice.new(2, 2)).call

    assert_equal 1, @mirelle.reload.spell_slots_used.to_h["1"].to_i
    assert_equal @pip.hit_points["max"] - 2, current_hit_points(@pip), "2 + 2, Wisdom +3, Disciple of Life +3"
  end

  private

  def walk_pip_to(column)
    sign_in @pip_player
    patch game_table_board_token_move_path(@game_table, @pip_token), params: { column:, row: 5 }, as: :turbo_stream
  end
end
