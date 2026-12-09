require "test_helper"

# Scenario 3, the barbarian and the rogue of level 5 (Obsidian note « Scénarios de partie D&D »): Grom, a goliath
# berserker (Strength 16, great axe), and Pip, a halfling thief (Dexterity 16, rapier), against two bandits. A rule
# the server does not work out yet is skipped with its gap
class BarbarianAndRogueTest < ActionDispatch::IntegrationTest
  include RuleScenarioTable

  setup do
    build_the_table(starting_level: 5)
    @grom_player, @grom = add_hero("Grom", class_name: "Barbare", subclass: "Voie du Berserker", background: "Soldat",
                                           species: "Goliath", items: %w[greataxe],
                                           scores: { strength: 16, dexterity: 14, constitution: 16, intelligence: 8,
                                                     wisdom: 12, charisma: 10 })
    @pip_player, @pip = add_hero("Pip", class_name: "Roublard", subclass: "Voleur", background: "Criminel",
                                        species: "Halfelin", size: "Petite", items: %w[rapier leather-armor],
                                        scores: { strength: 8, dexterity: 16, constitution: 14, intelligence: 12,
                                                  wisdom: 12, charisma: 10 })
    @bandits = creatures("bandit", quantity: 2)
    @grom_token = place(@grom, 10, 10)
    @pip_token = place(@pip, 12, 11)
    @bandit_tokens = [place(@bandits[0], 11, 10, number: 1), place(@bandits[1], 11, 11, number: 2)]
  end

  test "S3.01 Extra Attack: two attacks for one action at level 5" do
    start_the_turns(@grom_token, *@bandit_tokens)
    weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2)
    weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2)

    assert_equal 2, @game_table.chat_messages.where(event_key: "weapon_attack_missed").count
    assert_raises(TurnAttacks::WeaponAttack::Refused) do
      weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2)
    end
  end

  test "S3.01 bis between two attacks of one action, the card keeps « Action » left and says the attack left" do
    start_the_turns(@grom_token, *@bandit_tokens)
    sign_in @grom_player
    weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2)

    get game_table_path(@game_table)
    assert_select "#game-room-player-turn-card [data-spec='turn-card.attacks-left']", text: "1"
    assert_select "#game-room-player-turn-card [data-spec='turn-card.reserve-under-way']", text: /Action/
    assert_select "#game-room-player-turn-card [data-spec='turn-card.reserve-spent']", text: /Action/, count: 0

    weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2)
    get game_table_path(@game_table)
    assert_select "#game-room-player-turn-card [data-spec='turn-card.attacks-left']", count: 0
    assert_select "#game-room-player-turn-card [data-spec='turn-card.reserve-spent']", text: /Action/
  end

  test "S3.01 the window « Attaquer » counts the attacks of the action: « Attaque 2 sur 2 » after the first" do
    start_the_turns(@grom_token, *@bandit_tokens)
    sign_in @grom_player
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_includes response.body, "Attaque 1 sur 2"

    weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2)
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_includes response.body, "Attaque 2 sur 2"
  end

  test "S3.01 ter the second attack keeps the creature of the first chosen, with « Attaquer » ready" do
    start_the_turns(@grom_token, *@bandit_tokens)
    sign_in @grom_player
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_select "input[name=target][checked]", count: 0

    weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[1], 2)
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_select "input[name=target][value='#{@bandit_tokens[1].id}'][checked]", count: 1
    assert_select "button[type=submit][data-turn-attack-form-target=submit]:not([disabled])"
    assert_select "p[role=status]", text: "Cliquez un autre jeton pour changer de cible."
  end

  test "S3.01 bis undone from the feed, the last attack comes back, then the action with the first" do
    start_the_turns(@grom_token, *@bandit_tokens)
    first, second = Array.new(2) { weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2).chat_message }

    undo(second)
    assert_equal [1, ["action"]], @grom_token.reload.values_at(:attacks_made, :turn_actions_spent)
    undo(first)
    assert_equal [0, []], @grom_token.reload.values_at(:attacks_made, :turn_actions_spent)
  end

  test "S3.01 quater an attack of the last round undone leaves the attacks of the turn going on" do
    start_the_turns(@grom_token, *@bandit_tokens)
    old_line = weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 2).chat_message
    3.times { TurnByTurns::NextTurn.new(@game_table, random: FixedDice.new(*Array.new(20, 10))).call }
    weapon_attack(@grom_token.reload, "Hache à deux mains", @bandit_tokens[0], 2)

    undo(old_line)
    assert_equal [1, ["action"]], @grom_token.reload.values_at(:attacks_made, :turn_actions_spent)
  end

  test "S3.01 ter Extra Attacks of two classes do not add up, the fighter gets a third at level 11" do
    class_field = @grom.sheet_fields.find { |field| field["key"] == "class" }
    fighter_counts = class_field.dig("effects", "Guerrier", "attacks_per_action")

    assert_equal [1, 2, 3, 4], fighter_counts.values_at(0, 4, 10, 19)
    assert_equal 2, CharacterSheets::AttacksPerAction.new(@grom).count
    assert_equal 1, CharacterSheets::AttacksPerAction.new(@pip).count
  end

  test "S3.02 the rage adds 2 to the damage of Strength" do
    sign_in @grom_player
    post game_table_character_vital_stance_path(@game_table, @grom), params: { key: "rage" }
    line = CharacterSheets::WeaponAttacks.new(@grom.reload).call[weapon_line(@grom, "Hache à deux mains")]

    assert_match(/\A1d12\+5/, line["damage"])
  end

  test "S3.03 the rage ends when the barbarian neither attacked nor was hurt since their turn" do
    skip "Gap: what lasts is not counted (play_state)"
    start_the_turns(@grom_token, @bandit_tokens[0])
    sign_in @grom_player
    post game_table_character_vital_stance_path(@game_table, @grom), params: { key: "rage" }
    4.times { TurnByTurns::NextTurn.new(@game_table, random: FixedDice.new(*Array.new(20, 10))).call }

    assert_nil @grom.reload.stance
  end

  test "S3.04 Sneak Attack adds 3d6 when an ally stands beside the target" do
    skip "Gap: Sneak Attack is not worked out"
    start_the_turns(@pip_token, *@bandit_tokens)
    weapon_attack(@pip_token, "Rapière", @bandit_tokens[1], 10, 4, 3, 3, 3)

    assert_match(/sournoise/i, feed_text)
  end

  test "S3.05 Cunning Action: the rogue disengages with their bonus action" do
    skip "Gap: Cunning Action is not offered, Disengage spends the action"
    start_the_turns(@pip_token, *@bandit_tokens)
    GeneralActions::Take.new(@pip_token, "disengage").call

    assert_includes @pip_token.reload.turn_actions_spent, "bonus_action"
  end

  test "S3.06 Dodge gives disadvantage to the attacks against the dodger" do
    start_the_turns(@pip_token, *@bandit_tokens)
    GeneralActions::Take.new(@pip_token, "dodge").call
    give_the_turn_to(@bandit_tokens[1])
    creature_attack(@bandit_tokens[1], @pip_token, "hit", 15, 3)

    assert_match(/désavantage/i, feed_text)
  end

  test "S3.07 Uncanny Dodge is offered as a reaction to a hit" do
    skip "Gap: only the spells of reaction are offered"
    start_the_turns(@bandit_tokens[1], @pip_token)
    hit_line = creature_attack(@bandit_tokens[1], @pip_token, "hit", 18)

    assert_equal ReactionOffers::AWAITED, hit_line.reload.event_params["reaction"]
  end

  test "S3.08 grappled, the speed is 0" do
    start_the_turns(@pip_token, *@bandit_tokens)
    @pip.add_condition("grappled")
    @pip.save!
    sign_in @pip_player
    patch game_table_board_token_move_path(@game_table, @pip_token), params: { column: 14, row: 11 }, as: :turbo_stream

    assert_equal 12, @pip_token.reload.column
  end

  test "S3.06 ter the companion of Pip dodges: its new condition reaches the window of the game master" do
    wolf = creatures("wolf").first
    wolf.update!(kind: "companion", owner_character: @pip)
    wolf_token = place(wolf, 14, 11)
    start_the_turns(wolf_token, *@bandit_tokens)
    sign_in @pip_player

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post game_table_board_token_general_action_path(@game_table, wolf_token), params: { choice: "dodge" },
                                                                                as: :turbo_stream
    end

    assert_response :success
    assert_includes wolf.reload.conditions, "dodging"
    assert(streams.any? { |stream| stream["target"] == "npc-#{wolf.id}-conditions" })
  end

  test "S3.09 prone, standing up costs half the speed" do
    start_the_turns(@pip_token, *@bandit_tokens)
    @pip.add_condition("prone")
    @pip.save!
    sign_in @pip_player
    patch game_table_board_token_move_path(@game_table, @pip_token), params: { column: 18, row: 11 }, as: :turbo_stream

    speed = @pip_token.reload.speed_cells
    assert_equal [12 + (speed / 2), speed], [@pip_token.column, @pip_token.movement_spent]
    assert_not_includes @pip.reload.conditions, "prone"
  end

  test "S3.09 bis prone with less than half the speed left, the rogue cannot stand up" do
    start_the_turns(@pip_token, *@bandit_tokens)
    @pip_token.update!(movement_spent: @pip_token.speed_cells - 1)
    @pip.add_condition("prone")
    @pip.save!
    sign_in @pip_player
    patch game_table_board_token_move_path(@game_table, @pip_token), params: { column: 13, row: 11 }, as: :turbo_stream

    assert_equal 12, @pip_token.reload.column
    assert_includes @pip.reload.conditions, "prone"
  end

  test "S3.09 quater prone, a move no way leads to leaves the rogue prone, her speed unspent" do
    start_the_turns(@pip_token, *@bandit_tokens)
    @pip.add_condition("prone")
    @pip.save!

    assert_nil @pip_token.walk_as_a_player(99, 99)
    assert_equal 0, @pip_token.reload.movement_spent.to_i
    assert_includes @pip.reload.conditions, "prone"
  end

  test "S3.09 quinquies standing up by walking, the rogue's conditions reach the whole table" do
    start_the_turns(@pip_token, *@bandit_tokens)
    @pip.add_condition("prone")
    @pip.save!
    sign_in @pip_player

    streams = capture_turbo_stream_broadcasts(@game_table) do
      patch game_table_board_token_move_path(@game_table, @pip_token), params: { column: 18, row: 11 },
                                                                       as: :turbo_stream
    end

    assert(streams.any? { |stream| stream["targets"] == "#character-#{@pip.id}-conditions" })
  end

  test "S3.09 sexies prone, dropped on her own cell, the rogue stays prone, her speed unspent" do
    start_the_turns(@pip_token, *@bandit_tokens)
    @pip.add_condition("prone")
    @pip.save!
    sign_in @pip_player
    patch game_table_board_token_move_path(@game_table, @pip_token), params: { column: 12, row: 11 }, as: :turbo_stream

    assert_equal 0, @pip_token.reload.movement_spent.to_i
    assert_includes @pip.reload.conditions, "prone"
  end

  test "S3.09 ter prone on its turn, the zone the page draws keeps half the speed for standing up" do
    start_the_turns(@pip_token, *@bandit_tokens)
    @pip.add_condition("prone")
    @pip.save!
    sign_in @pip_player
    get game_table_path(@game_table)

    speed = @pip_token.reload.speed_cells
    assert_select "#turn-card-walk-#{@pip_token.id}[data-remaining-cells='#{speed - (speed / 2.0).ceil}']"
  end

  test "S3.06 bis Esquiver gives the condition until the next turn; undone from the feed, it is taken away" do
    start_the_turns(@pip_token, *@bandit_tokens)
    GeneralActions::Take.new(@pip_token, "dodge").call
    assert_includes @pip.reload.conditions, "dodging"

    FeedUndos.of(last_line).new(last_line).call
    assert_not_includes @pip.reload.conditions, "dodging"
  end

  test "S3.06 quater the dodge of the companion undone: its conditions go to the game master alone" do
    wolf = creatures("wolf").first
    wolf.update!(kind: "companion", owner_character: @pip)
    wolf_token = place(wolf, 14, 11)
    start_the_turns(wolf_token, *@bandit_tokens)
    GeneralActions::Take.new(wolf_token, "dodge").call
    sign_in @game_master

    table_streams = []
    game_master_streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      table_streams = capture_turbo_stream_broadcasts(@game_table) do
        post game_table_chat_message_undoing_path(@game_table, last_line), as: :turbo_stream
      end
    end

    assert_not_includes wolf.reload.conditions, "dodging"
    assert(game_master_streams.any? { |stream| stream["target"] == "npc-#{wolf.id}-conditions" })
    assert_not(table_streams.any? { |stream| stream["targets"] == "#character-#{wolf.id}-conditions" })
  end

  test "S3.10 the mastery of the great axe (Cleave) acts on a hit" do
    skip "Gap: a weapon mastery is only named"
    start_the_turns(@grom_token, *@bandit_tokens)
    weapon_attack(@grom_token, "Hache à deux mains", @bandit_tokens[0], 15, 3)

    assert_match(/Enchaînement/i, feed_text)
  end

  test "S3.11 Fast Movement adds 3 m to the speed of the barbarian" do
    skip "Gap: Fast Movement is only named"

    assert_in_delta 13.5, @grom.sheet["speed"].to_f
  end

  private

  def undo(line) = FeedUndos.of(line).new(line).call
end
