require "test_helper"

# The damage defenses of a player's character (decision of Anthony, 5 December: « calculées + à la main »): those its
# species grants (ChoiceEffects::GrantedDefenses), its magic items once attuned, its stance while it lasts (the rage,
# CharacterStances) and those the game master ticks by hand (CharacterDamageDefensesController), all read when a
# creature hurts it (TurnAttacks::DamageTaken)
class PlayerDamageDefensesTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  TYPES = %w[bludgeoning fire piercing poison slashing].freeze
  RAGE = { "key" => "rage", "label" => "Rage", "resource" => "rage", "turn_action" => "bonus_action",
           "damage_defenses" => { "resistance" => %w[bludgeoning piercing slashing] },
           "weapon_damage_bonus" => { "ability" => "strength", "by_level" => [2] * 8 + [3] * 12 } }.freeze

  setup do
    build_the_table
    @game_table.update!(template_snapshot: { "character_fields" => character_fields, "npc_fields" => npc_fields,
                                             "item_fields" => item_fields })
    grom.update!(sheet: grom.sheet.merge("class" => "Barbare", "species" => "Nain",
                                         "hp" => { "current" => 30, "max" => 30 }))
  end

  test "the species of Grom and his attuned magic item grant him their resistances, never written on his sheet" do
    cloak = grom.inventory_items.create!(name: "Cape", properties: { "attunement" => true, "resistances" => ["fire"] })
    assert_equal ["poison"], grom.granted_damage_defenses["resistance"]

    cloak.update!(attuned: true)

    assert_equal %w[poison fire], grom.granted_damage_defenses["resistance"]
    assert_equal 5, grom.damage_defenses.apply(10, "fire").total
    assert_nil grom.sheet["resistances"]
  end

  test "in rage, Grom spends a use and the bonus action of his turn, and resists the slashing damage" do
    start_the_turns
    sign_in @player

    post game_table_character_vital_stance_path(@game_table, grom), params: { key: "rage" }, as: :turbo_stream

    assert_response :ok
    assert_equal ["rage", 1], [grom.stance, grom.resource("rage").used]
    assert_includes @grom_token.reload.turn_actions_spent, "bonus_action"
    assert_equal "stance_taken", @game_table.chat_messages.last.event_key
    assert_equal 4, grom.damage_defenses.apply(8, "slashing").total
  end

  test "on his turn, the rage is a line of « Actions »: taken there, its state is shown, the line gone" do
    start_the_turns
    sign_in @player
    get new_game_table_board_token_general_action_path(@game_table, @grom_token)
    assert_select "input[name=choice][value='stance:rage']:not([disabled])"

    post game_table_board_token_general_action_path(@game_table, @grom_token), params: { choice: "stance:rage" },
                                                                               as: :turbo_stream

    assert_response :ok
    assert_equal ["rage", 1], [grom.reload.stance, grom.resource("rage").used]
    assert_includes @grom_token.reload.turn_actions_spent, "bonus_action"
    assert_equal "stance_taken", @game_table.chat_messages.last.event_key
    get new_game_table_board_token_general_action_path(@game_table, @grom_token)
    assert_select "input[value='stance:rage']", count: 0
  end

  test "from « Actions », the rage is refused once the bonus action is spent, and greyed with the reason" do
    start_the_turns
    @grom_token.spend_turn_action_as_a_player("bonus_action")
    sign_in @player
    get new_game_table_board_token_general_action_path(@game_table, @grom_token)
    assert_select "input[value='stance:rage'][disabled]"

    post game_table_board_token_general_action_path(@game_table, @grom_token), params: { choice: "stance:rage" },
                                                                               as: :turbo_stream

    assert_response :unprocessable_content
    assert_nil grom.reload.stance
  end

  test "a player cannot rage again, nor on the turn of another fighter; the game master may" do
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    sign_in @player
    post game_table_character_vital_stance_path(@game_table, grom), params: { key: "rage" }, as: :turbo_stream
    assert_response :unprocessable_content

    sign_in @game_master
    post game_table_character_vital_stance_path(@game_table, grom), params: { key: "rage" }, as: :turbo_stream
    assert_response :ok
    post game_table_character_vital_stance_path(@game_table, grom), params: { key: "rage" }, as: :turbo_stream
    assert_response :unprocessable_content
  end

  test "once the bonus action of his turn is spent, the rage is greyed with the reason, and refused" do
    start_the_turns
    @grom_token.spend_turn_action_as_a_player("bonus_action")
    sign_in @player

    post game_table_character_vital_stance_path(@game_table, grom), params: { key: "rage" }, as: :turbo_stream

    assert_response :unprocessable_content
    assert_nil grom.stance
    assert_select "turbo-stream[target=character-#{grom.id}-stance] button[disabled][title*='Action bonus']"
  end

  test "the rage ends by hand, at 0 hit points, or by a rest" do
    sign_in @game_master
    post game_table_character_vital_stance_path(@game_table, grom), params: { key: "rage" }, as: :turbo_stream
    delete game_table_character_vital_stance_path(@game_table, grom), as: :turbo_stream
    assert_nil grom.stance
    assert_equal "stance_ended", @game_table.chat_messages.last.event_key

    post game_table_character_vital_stance_path(@game_table, grom), params: { key: "rage" }, as: :turbo_stream
    patch game_table_character_vital_path(@game_table, grom), params: { hit_points_delta: -30 }, as: :turbo_stream
    assert_nil grom.stance

    grom.update!(stance: "rage")
    post short_rest_game_table_character_vital_path(@game_table, grom), as: :turbo_stream
    assert_nil grom.stance
  end

  test "in rage, his attacks of Strength add the bonus of his level, never his bow" do
    lines = -> { CharacterSheets::WeaponAttacks.new(grom).call.index_by { |line| line["name"] } }
    assert_equal "1d8+3 tranchants", lines.call["Hache"]["damage"]
    bow_damage = lines.call["Arc court"]["damage"]

    grom.update!(stance: "rage")
    assert_equal [3, "1d8+5 tranchants"], lines.call["Hache"].values_at("to_hit", "damage")
    assert_equal bow_damage, lines.call["Arc court"]["damage"]

    start_the_turns
    attack_and_roll_damage(@grom_token.reload, 0, @goblin.id, FixedDice.new(15, 4))
    assert_equal 4 + 3 + 2, @game_table.chat_messages.last.event_params["damage"]
  end

  test "the game master ticks a resistance by hand; a player cannot" do
    sign_in @player
    patch game_table_character_vital_damage_defenses_path(@game_table, grom),
          params: { damage_defenses: { "resistances" => ["fire"] } }, as: :turbo_stream
    assert_response :not_found

    sign_in @game_master
    patch game_table_character_vital_damage_defenses_path(@game_table, grom),
          params: { damage_defenses: { "resistances" => ["", "fire", "laser"], "immunities" => [""] } },
          as: :turbo_stream

    assert_response :ok
    assert_equal ["fire"], grom.sheet["resistances"]
    assert_not grom.sheet.key?("immunities")
    assert_select "turbo-stream[targets='#character-#{grom.id}-damage-defenses']", text: /Résistances : feu et poison/
  end

  private

  def grom
    @grom_token.character.reload
  end

  def character_fields
    fields = CHARACTER_FIELDS["fields"] + [
      { "key" => "class", "label" => "Classe", "type" => "choice", "options" => ["Barbare"],
        "effects" => { "Barbare" => { "resources" => [{ "key" => "rage", "label" => "Rage", "uses" => [2] * 20,
                                                          "recovery" => "short_rest_one" }] } } },
      { "key" => "species", "label" => "Espèce", "type" => "choice", "options" => ["Nain"],
        "effects" => { "Nain" => { "damage_defenses" => { "resistance" => ["poison"] } } } },
      { "key" => "hp", "label" => "PV", "type" => "resource", "receives_damage" => true },
      defense_field("resistances", "Résistances", "resistance"),
      defense_field("immunities", "Immunités", "immunity")
    ]
    CHARACTER_FIELDS.merge("fields" => fields, "stances" => [RAGE],
                           "turn_actions" => CHARACTER_FIELDS["turn_actions"] + [{ "key" => "bonus_action",
                                                                                     "label" => "Action bonus" }])
  end

  def defense_field(key, label, kind)
    { "key" => key, "label" => label, "type" => "picks", "at_creation" => false, "options" => TYPES,
      "labels" => %w[contondant feu perforant poison tranchant], "damage_defense" => kind }
  end

  def npc_fields
    { "fields" => NPC_FIELDS["fields"] }
  end

  def item_fields
    { "fields" => [{ "key" => "attunement", "label" => "Lien", "type" => "boolean" },
                   defense_field("resistances", "Résistances", "resistance").except("at_creation")] }
  end
end
