require "test_helper"

# Scenario 2, the spellcasters (Obsidian note « Scénarios de partie D&D »): Ilvara, an elf wizard of level 5
# (Intelligence 16: save DC 14, +6 to hit), and Mirelle, a human cleric of the Life Domain (Wisdom 16), against four
# goblin warriors. A rule the server does not work out yet is skipped with its gap
class SpellcastersTest < ActionDispatch::IntegrationTest
  include SpellDeckFrame
  include RuleScenarioTable

  SCORES = { strength: 8, dexterity: 14, constitution: 14, intelligence: 16, wisdom: 12, charisma: 10 }.freeze

  setup do
    build_the_table(starting_level: 5)
    _, @ilvara = add_hero("Ilvara", class_name: "Magicien", subclass: "Évocateur", background: "Sage", species: "Elfe",
                                    scores: SCORES, spellbook: %w[fireball magic-missile shield web],
                                    spell_keys: %w[fire-bolt fireball magic-missile shield web])
    @mirelle_player, @mirelle = add_hero("Mirelle", class_name: "Clerc", subclass: "Domaine de la Vie", background: "Acolyte",
                                      species: "Humain", scores: SCORES.merge(intelligence: 10, wisdom: 16),
                                      spell_keys: %w[sacred-flame healing-word guiding-bolt])
    @goblins = creatures("goblin-warrior", quantity: 4)
    @ilvara_token = place(@ilvara, 5, 5)
    @mirelle_token = place(@mirelle, 6, 5)
    @goblin_tokens = @goblins.each_with_index.map do |goblin, index|
      place(goblin, 12 + (index % 2), 5 + (index / 2), number: index + 1)
    end
  end

  test "S2.01 Fireball spends a slot of level 3 and the action" do
    start_the_turns(@ilvara_token, *@goblin_tokens)
    TurnSpells::Cast.new(@ilvara_token, "fireball", "3").call

    assert_includes @ilvara_token.reload.turn_actions_spent, "action"
    assert_equal 1, @ilvara.reload.spell_slots_used.to_h["3"].to_i
  end

  test "S2.01 bis after her Fireball, « Demander un jet » of the game master offers her spell DC, on her turn only" do
    start_the_turns(@ilvara_token, *@goblin_tokens)
    sign_in @game_master
    get game_table_roll_difficulties_path(@game_table)
    assert_select "button[data-just-cast]", count: 0

    TurnSpells::Cast.new(@ilvara_token, "fireball", "3").call
    get game_table_roll_difficulties_path(@game_table)
    assert_select "button[data-just-cast][data-offer-name=Ilvara]", count: 1
    assert_select "button[data-just-cast]", text: /DD des sorts/

    @game_table.turn_by_turn.update!(current_board_token: @goblin_tokens.first)
    get game_table_roll_difficulties_path(@game_table)
    assert_select "button[data-just-cast]", count: 0
  end

  test "S2.01 ter a save asked from a goblin's turn says the goblin causes it; never another fighter, nor a hidden one" do
    start_the_turns(@goblin_tokens.first, @ilvara_token)
    game_master = @game_table.participations.game_master.sole
    ask = lambda do |token|
      RollRequests::Sender.new(game_master, participation_ids: [@ilvara.participation.id], sides: 20, count: 1,
                                            origin_token_id: token.id.to_s).call
    end

    request = ask.call(@goblin_tokens.first)
    assert_equal @goblins.first, request.origin_character
    helpers = ApplicationController.helpers
    I18n.with_locale(:fr) do
      assert_equal "Provoqué par #{@goblins.first.name}", helpers.roll_request_origin_text(request)
      @goblin_tokens.first.update!(hidden: true)
      assert_nil helpers.roll_request_origin_text(request.reload)
    end
    assert_nil ask.call(@ilvara_token).origin_character
  end

  test "S2.02 Fireball asks each goblin for a Dexterity save and takes 8d6, half on a success" do
    skip "Gap: the damage and the save of a spell are text"
    start_the_turns(@ilvara_token, *@goblin_tokens)
    TurnSpells::Cast.new(@ilvara_token, "fireball", "3").call

    assert(@game_table.roll_requests.any? || @goblins.any? { |goblin| goblin.reload.hit_points["current"] < 7 })
  end

  test "S2.03 Magic Missile always hits, three darts of 1d4+1" do
    skip "Gap: the damage of a spell is text"
    start_the_turns(@ilvara_token, *@goblin_tokens)
    TurnSpells::Cast.new(@ilvara_token, "magic-missile", "1").call

    assert_operator current_hit_points(@goblins.first), :<, 10
  end

  test "S2.04 Fire Bolt rolls a spell attack against the armour class" do
    skip "Gap: a spell attack is not rolled"
    start_the_turns(@ilvara_token, *@goblin_tokens)
    TurnSpells::Cast.new(@ilvara_token, "fire-bolt").call

    assert_match(/touché|raté/i, feed_text)
  end

  test "S2.05 Healing Word gives back 2d4, the Wisdom modifier and Disciple of Life (2 + the level of the slot)" do
    wound(@ilvara, 12)
    start_the_turns(@mirelle_token, @ilvara_token)
    TurnSpells::Cast.new(@mirelle_token, "healing-word", "1").healing([@ilvara.id], random: FixedDice.new(3, 1)).call

    assert_equal @ilvara.hit_points["max"] - 2, current_hit_points(@ilvara)
    assert_equal "Mirelle lance Mot de guérison (niveau 1) : Ilvara récupère 10 PV (2d4+6)", feed_text
  end

  test "S2.05 bis cast with a slot of level 2, Healing Word rolls 4d4; undone, the hit points are taken back" do
    wound(@ilvara, 20)
    start_the_turns(@mirelle_token, @ilvara_token)
    TurnSpells::Cast.new(@mirelle_token, "healing-word", "2").healing([@ilvara.id], random: FixedDice.new(1, 1, 1, 1)).call
    assert_equal @ilvara.hit_points["max"] - 9, current_hit_points(@ilvara)

    FeedUndos.of(last_line).new(last_line).call
    assert_equal @ilvara.hit_points["max"] - 20, current_hit_points(@ilvara)
  end

  test "S2.05 quater from her deck, Mirelle chooses Ilvara on the card of Healing Word" do
    wound(@ilvara, 10)
    start_the_turns(@mirelle_token, @ilvara_token)
    sign_in @mirelle_player
    post game_table_board_token_spell_cast_path(@game_table, @mirelle_token),
         params: { spell: "healing-word", slot: "1", targets: { "healing-word" => [@ilvara.id] } }, as: :turbo_stream

    assert_response :success
    assert_operator current_hit_points(@ilvara), :>, @ilvara.hit_points["max"] - 10
    assert_includes response.body, "Cible"
    healed = last_line.event_params["healed"].sole
    assert_select "turbo-stream[target=#{CreatureAttacksHelper::ROLL_WINDOW_ID}] [data-controller=dice-roll-animation]"
    assert_includes response.body, "Ilvara : +#{healed['hit_points_healed']} PV", "its dice and what it gave back"
  end

  test "S2.05 bis undone, the healing taken back is sent with its target" do
    wound(@ilvara, 20)
    start_the_turns(@mirelle_token, @ilvara_token)
    TurnSpells::Cast.new(@mirelle_token, "healing-word", "1").healing([@ilvara.id], random: FixedDice.new(1, 1)).call

    assert_equal [@ilvara], FeedUndos.of(last_line).new(last_line).call.healed
  end

  test "S2.05 octies a goblin is never healed by a player, on the turn or out of a fight" do
    goblin = @goblins.first
    wound(goblin, 3)
    start_the_turns(@mirelle_token, @goblin_tokens.first)

    assert_raises(TurnSpells::Cast::Refused) do
      TurnSpells::Cast.new(@mirelle_token, "healing-word", "1").healing([goblin.id], random: FixedDice.new(3, 1)).call
    end
    @game_table.turn_by_turn.destroy!
    assert_raises(TurnSpells::Cast::Refused) do
      TurnSpells::NarrationCast.new(@mirelle.reload, "healing-word", "1").healing([goblin.id], random: FixedDice.new(3, 1)).call
    end
    assert_equal goblin.hit_points["max"] - 3, current_hit_points(goblin)
  end

  test "S2.05 nonies Healing Word sent without a target is refused: no slot nor action spent, the card says why" do
    wound(@ilvara, 10)
    start_the_turns(@mirelle_token, @ilvara_token)
    sign_in @mirelle_player
    post game_table_board_token_spell_cast_path(@game_table, @mirelle_token),
         params: { spell: "healing-word", slot: "1" }, as: :turbo_stream

    assert_response :unprocessable_content
    assert_includes response.body, "Choisissez au moins une cible à soigner."
    assert_empty @mirelle_token.reload.turn_actions_spent
    assert_equal 0, @mirelle.reload.spell_slots_used.to_h["1"].to_i
  end

  test "S2.05 decies Healing Word sent on Ilvara dead alone is refused: the card says a dead character is not healed" do
    wound(@ilvara, @ilvara.hit_points["current"] + @ilvara.hit_points["max"])
    start_the_turns(@mirelle_token, @ilvara_token)
    sign_in @mirelle_player
    post game_table_board_token_spell_cast_path(@game_table, @mirelle_token),
         params: { spell: "healing-word", slot: "1", targets: { "healing-word" => [@ilvara.id] } }, as: :turbo_stream

    assert_response :unprocessable_content
    assert_includes response.body, "Un personnage mort ne peut pas être soigné."
    assert_equal 0, @mirelle.reload.spell_slots_used.to_h["1"].to_i
  end

  test "S2.05 ter Healing Word heals one creature, not two" do
    start_the_turns(@mirelle_token, @ilvara_token)

    assert_raises(TurnSpells::Cast::Refused) do
      TurnSpells::Cast.new(@mirelle_token, "healing-word", "1").healing([@ilvara.id, @mirelle.id]).call
    end
  end

  test "S2.05 quinquies Healing Word reaches 18 metres: Ilvara 21 metres away is refused" do
    @ilvara_token.update!(column: 20, row: 5)
    start_the_turns(@mirelle_token, @ilvara_token)

    assert_raises(TurnSpells::Cast::Refused) do
      TurnSpells::Cast.new(@mirelle_token, "healing-word", "1").healing([@ilvara.id], random: FixedDice.new(3, 1)).call
    end
  end

  test "S2.05 sexies Cure Wounds touches: Ilvara beside Mirelle is healed, two cells away she is not" do
    wound(@ilvara, 10)
    start_the_turns(@mirelle_token, @ilvara_token)
    TurnSpells::Cast.new(@mirelle_token, "cure-wounds", "1").healing([@ilvara.id], random: FixedDice.new(4, 4)).call
    assert_equal @ilvara.hit_points["max"], current_hit_points(@ilvara)

    @ilvara_token.update!(column: 4, row: 5)
    @mirelle_token.update!(turn_actions_spent: [])
    assert_raises(TurnSpells::Cast::Refused) do
      TurnSpells::Cast.new(@mirelle_token, "cure-wounds", "1").healing([@ilvara.id], random: FixedDice.new(4, 4)).call
    end
  end

  test "S2.05 septies on the card of Healing Word, Ilvara out of range is greyed, Mirelle may be chosen" do
    @ilvara_token.update!(column: 20, row: 5)
    start_the_turns(@mirelle_token, @ilvara_token)
    sign_in @mirelle_player
    open_the_room_and_its_spell_deck

    targets = "#spell-deck-card-healing-word input[name='targets[healing-word][]']"
    assert_select "#{targets}[value='#{@ilvara.id}'][disabled]"
    assert_select "#{targets}[value='#{@mirelle.id}']:not([disabled])"
  end

  test "S2.05 undecies on the card of Healing Word, Ilvara dead beside Mirelle is greyed and said dead" do
    wound(@ilvara, @ilvara.hit_points["current"] + @ilvara.hit_points["max"])
    start_the_turns(@mirelle_token, @ilvara_token)
    sign_in @mirelle_player
    open_the_room_and_its_spell_deck

    targets = "#spell-deck-card-healing-word input[name='targets[healing-word][]']"
    assert_select "#{targets}[value='#{@ilvara.id}'][disabled]"
    assert_select "#spell-deck-card-healing-word label[title='Mort']", text: /Ilvara/
    assert_select "#{targets}[value='#{@mirelle.id}']:not([disabled])"
  end

  test "S2.05 octies Heal gives back 70 hit points and 10 more for each slot above the 6th, without a die" do
    entry = Catalogs::TableCatalog.new(@game_table).entries("spell").find_by!(key: "heal")
    heal = { "key" => "heal", "level" => 6, "properties" => entry.properties }
    wound(@ilvara, 30)

    healed = TurnSpells::Healing.new(@mirelle, heal, 8, [@ilvara.reload], random: FixedDice.new).call
    assert_equal "90+10", healed.sole["notation"], "Disciple of Life: 2 + 8"
    assert_equal @ilvara.hit_points["max"], current_hit_points(@ilvara)
  end

  test "S2.06 Bless held, then Web: each caster holds the spell they cast" do
    start_the_turns(@mirelle_token, @ilvara_token, *@goblin_tokens)
    TurnSpells::Cast.new(@mirelle_token, "bless", "1").call
    give_the_turn_to(@ilvara_token)
    TurnSpells::Cast.new(@ilvara_token, "web", "2").call

    assert_equal ["Bénédiction", "Toile d'araignée"], [@mirelle.reload.concentration_spell, @ilvara.reload.concentration_spell]
  end

  test "S2.07 Bless gives its targets 1d4 to their attacks and saves" do
    skip "Gap: the effect of a spell that lasts is not worked out (play_state)"
    start_the_turns(@mirelle_token, *@goblin_tokens)
    TurnSpells::Cast.new(@mirelle_token, "bless", "1").call

    assert @ilvara.reload.conditions.present?
  end

  test "S2.08 concentration ends with the duration of its spell" do
    skip "Gap: the duration of a spell is not counted (play_state)"
    start_the_turns(@mirelle_token, @goblin_tokens.first)
    TurnSpells::Cast.new(@mirelle_token, "bless", "1").call
    22.times { TurnByTurns::NextTurn.new(@game_table, random: FixedDice.new(*Array.new(50, 10))).call }

    assert_nil @mirelle.reload.concentration_spell
  end

  test "S2.09 a goblin hits Ilvara who concentrates: a concentration save of DC 10 is asked" do
    start_the_turns(@goblin_tokens.first, @ilvara_token)
    @goblin_tokens.first.update!(column: 6, row: 6)
    @ilvara.update!(concentration_spell: "Toile d'araignée")
    creature_attack(@goblin_tokens.first, @ilvara_token, "hit", 18)
    damage_line = creature_attack(@goblin_tokens.first, @ilvara_token, "damage", 3)
    RollRequests::ConcentrationSave.new(@ilvara.reload => damage_line.event_params["damage"]).call

    assert_equal 10, @game_table.roll_requests.last.difficulty
  end

  test "S2.09 bis a breath hurts Ilvara and Mirelle who concentrate: one request, each against the DC of her damage" do
    @ilvara.update!(concentration_spell: "Toile d'araignée")
    @mirelle.update!(concentration_spell: "Bénédiction")
    [@ilvara, @mirelle].each do |character|
      key = character.hit_points_field["key"]
      character.update!(sheet: character.sheet.merge(key => { "current" => 100, "max" => 100 }))
    end
    game_master = @game_table.participations.game_master.first
    breath = RollRequests::Sender.new(game_master, field_key: "dexterity_save", difficulty: 15, damage: "8d6 feu",
                                                   half_on_success: "1",
                                                   participation_ids: [@ilvara.participation_id, @mirelle.participation_id]).call
    ilvara_answer, mirelle_answer = breath.answers.sort_by(&:participation_id)
    RollRequests::AnswerRoller.new(@ilvara.participation, ilvara_answer, random: FixedDice.new(1)).call
    RollRequests::AnswerRoller.new(@mirelle.participation, mirelle_answer, random: FixedDice.new(20, *[6] * 8)).call

    request = @game_table.roll_requests.last
    assert request.concentration?
    assert_equal [@ilvara.participation_id, @mirelle.participation_id], request.answers.map(&:participation_id).sort
    assert_equal({ @ilvara.participation_id => 24, @mirelle.participation_id => 12 },
                 request.answers.to_h { |answer| [answer.participation_id, answer.difficulty] })
    assert_nil request.difficulty
  end

  test "S2.09 ter each concentration save is judged against its own DC" do
    @ilvara.update!(concentration_spell: "Toile d'araignée")
    @mirelle.update!(concentration_spell: "Bénédiction")
    RollRequests::ConcentrationSave.new(@ilvara => 30, @mirelle => 8).call
    ilvara_answer, mirelle_answer = @game_table.roll_requests.last.answers.sort_by(&:participation_id)

    RollRequests::AnswerRoller.new(@ilvara.participation, ilvara_answer, random: FixedDice.new(12)).call
    RollRequests::AnswerRoller.new(@mirelle.participation, mirelle_answer, random: FixedDice.new(12)).call

    assert_equal [:failure, :success], [ilvara_answer.reload.outcome, mirelle_answer.reload.outcome]
    assert_nil @ilvara.reload.concentration_spell
    assert_equal "Bénédiction", @mirelle.reload.concentration_spell
  end

  test "S2.09 quater « Redemander » asks each one again against her own DC" do
    @ilvara.update!(concentration_spell: "Toile d'araignée")
    @mirelle.update!(concentration_spell: "Bénédiction")
    RollRequests::ConcentrationSave.new(@ilvara => 30, @mirelle => 8).call
    sign_in @game_table.participations.game_master.first.user
    get game_table_path(@game_table)
    assert_select "#game-room-roll-tracker li", text: /Ilvara.*DD 15/m
    assert_select "#game-room-roll-tracker p", text: /Sans DD/, count: 0

    post game_table_roll_requests_path(@game_table),
         params: ApplicationController.helpers.roll_request_again_params(@game_table.roll_requests.last), as: :turbo_stream

    asked_again = @game_table.roll_requests.last
    assert_equal({ @ilvara.participation_id => 15, @mirelle.participation_id => 10 },
                 asked_again.answers.to_h { |answer| [answer.participation_id, answer.difficulty] })
  end

  test "S2.10 hit by a goblin, Ilvara is offered Shield" do
    start_the_turns(@goblin_tokens.first, @ilvara_token)
    @goblin_tokens.first.update!(column: 6, row: 6)
    hit_line = creature_attack(@goblin_tokens.first, @ilvara_token, "hit", 10)

    assert_equal ReactionOffers::AWAITED, hit_line.reload.event_params["reaction"]
  end

  test "S2.11 Shield turns a hit of 14 into a miss against 12 + 5: no damage" do
    skip "Gap: Shield is cast, the game master still judges the miss"
    start_the_turns(@goblin_tokens.first, @ilvara_token)
    @goblin_tokens.first.update!(column: 6, row: 6)
    hit_line = creature_attack(@goblin_tokens.first, @ilvara_token, "hit", 10)
    TurnSpells::Cast.new(@ilvara_token, "shield", "1", reaction_to: hit_line).call
    before = current_hit_points(@ilvara)
    creature_attack(@goblin_tokens.first, @ilvara_token, "damage", 3)

    assert_equal before, current_hit_points(@ilvara)
  end

  test "S2.12 Guiding Bolt gives advantage to the next attack against its target" do
    skip "Gap: the effect of a spell that lasts is not worked out (play_state)"
    start_the_turns(@mirelle_token, *@goblin_tokens)
    TurnSpells::Cast.new(@mirelle_token, "guiding-bolt", "1").call

    assert(@goblins.any? { |goblin| goblin.reload.conditions.present? })
  end

  test "S2.13 the spell save DC and attack of Ilvara are 14 and +6" do
    values = @ilvara.computed_sheet_values[:values]

    assert_equal [14, 6], values.values_at("spell_save_dc", "spell_attack_bonus").map(&:to_i)
  end
end
