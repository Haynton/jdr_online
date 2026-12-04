require "test_helper"

# The window « Sorts » of the card of a player's turn (decisions of 4 December): a spell is cast with the action of
# the turn its casting time names (SpellCasting), a spell of level 1 or more spends the slot chosen (its level or
# higher), a spell that needs concentration ends the one held; a line in the feed, the game master does the rest. The
# concentration is ended by hand by the player or the game master (TurnSpells::Cast,
# GameTables::BoardTokens::SpellCastsController, GameTables::CharacterConcentrationsController)
class TurnSpellCastsTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  TURN_ACTIONS = [{ "key" => "action", "label" => "Action" },
                  { "key" => "bonus_action", "label" => "Action bonus" }].freeze
  SPELL_CASTING = { "casting_time_from" => "casting_time", "concentration_from" => "concentration",
                    "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" },
                                        { "casting_time" => "Action bonus", "turn_action" => "bonus_action" }] }.freeze
  # [key, name, level, casting time, concentration]
  SPELLS = [["fire-bolt", "Trait de feu", 0, "Action", false],
            ["magic-missile", "Projectile magique", 1, "Action", false],
            ["shield", "Bouclier", 1, "Réaction, quand vous êtes touché", false],
            ["bless", "Bénédiction", 1, "Action", true],
            ["misty-step", "Foulée brumeuse", 2, "Action bonus", false],
            ["blur", "Flou", 2, "Action", true]].freeze

  setup do
    build_the_table
    declare_the_spell_casting
    start_the_turns
    sign_in @player
    @grom = @grom_token.character
  end

  test "the window lists the spells with the action each spends, the others greyed with their casting time" do
    get new_game_table_board_token_spell_cast_path(@game_table, @grom_token)

    assert_response :ok
    assert_select "label", text: /Trait de feu\s+Action/m
    assert_select "label", text: /Foulée brumeuse\s+Action bonus/m
    assert_select "label", text: /Flou\s+Action\s+Concentration/m
    assert_select "input[type=radio][name=spell][value=shield][disabled]"
    assert_select "label", text: /Bouclier\s+Réaction/m
    assert_select "input[type=radio][name=slot][value='2']"
  end

  test "pills filter the spells by casting time: those the template lists, then the others under its name" do
    character_fields = @game_table.template_snapshot["character_fields"]
    spell_casting = SPELL_CASTING.merge("other_casting_times_label" => "Plus long")
    @game_table.update!(template_snapshot: { "character_fields" => character_fields.merge("spell_casting" => spell_casting) })

    get new_game_table_board_token_spell_cast_path(@game_table, @grom_token)

    pills = css_select("[data-table-filter-target=pill]").map { |pill| [pill["data-value"], pill.text] }
    assert_equal [["Action", "Action"], ["Action bonus", "Action bonus"], %w[other Plus\ long]], pills
    assert_select "label[data-casting=other]", text: /Bouclier/
  end

  test "a cantrip spends the action and no slot; a spell of level 1 then waits for the next turn" do
    cast("fire-bolt")

    assert_response :ok
    assert_equal ["action"], @grom_token.reload.turn_actions_spent
    assert_empty @grom.reload.spell_slots_used
    assert_equal ["spell_cast", { "fighter" => "Grom", "spell" => "Trait de feu" }], last_line_of_the_feed
    assert_includes response.body, "character-#{@grom.id}-spell-slots"

    cast("magic-missile", slot: "1")
    assert_response :unprocessable_content
    assert_empty @grom.reload.spell_slots_used
  end

  test "a spell spends the slot chosen, of its level or higher; the bonus action is still there" do
    cast("magic-missile", slot: "2")

    assert_response :ok
    assert_equal({ "2" => 1 }, @grom.reload.spell_slots_used)
    assert_equal ["spell_cast_with_slot", { "fighter" => "Grom", "spell" => "Projectile magique", "level" => 2 }],
                 last_line_of_the_feed

    cast("misty-step", slot: "2")
    assert_response :ok
    assert_equal({ "2" => 2 }, @grom.reload.spell_slots_used)
    assert_equal %w[action bonus_action], @grom_token.reload.turn_actions_spent
  end

  test "a slot below the level of the spell, none, or one all spent: nothing" do
    cast("misty-step", slot: "1")
    assert_response :unprocessable_content
    cast("misty-step")
    assert_response :unprocessable_content

    @grom.update!(spell_slots_used: { "2" => 2 })
    cast("misty-step", slot: "2")
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "a reaction is not cast on the turn, nor a spell the character does not know" do
    cast("shield", slot: "1")
    assert_response :unprocessable_content

    cast("wish", slot: "2")
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "a new spell of concentration ends the one held, both in the feed" do
    @grom.update!(concentration_spell: "Bénédiction")

    cast("blur", slot: "2")

    assert_response :ok
    assert_equal "Flou", @grom.reload.concentration_spell
    lines = @game_table.chat_messages.last(2).map { |line| [line.event_key, line.event_params["spell"]] }
    assert_equal [%w[concentration_ended Bénédiction], %w[spell_cast_with_slot Flou]], lines
  end

  test "out of its turn, or the game master: nothing" do
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    cast("fire-bolt")
    assert_response :unprocessable_content

    sign_in @game_master
    get new_game_table_board_token_spell_cast_path(@game_table, @grom_token)
    assert_response :not_found
  end

  test "the player or the game master ends the concentration by hand, written in the feed" do
    path = game_table_character_vital_concentration_path(@game_table, @grom)
    delete path, as: :turbo_stream
    assert_response :unprocessable_content

    @grom.update!(concentration_spell: "Flou")
    delete path, as: :turbo_stream
    assert_response :ok
    assert_nil @grom.reload.concentration_spell
    assert_equal "concentration_ended", @game_table.chat_messages.last.event_key

    @grom.update!(concentration_spell: "Flou")
    sign_in @game_master
    delete path, as: :turbo_stream
    assert_nil @grom.reload.concentration_spell

    @grom.update!(concentration_spell: "Flou")
    sign_in create_user("autre")
    delete path, as: :turbo_stream
    assert_response :not_found
    assert_equal "Flou", @grom.reload.concentration_spell
  end

  private

  # Grom is a mage of level 3 (4 slots of level 1, 2 of level 2) who knows the spells above
  def declare_the_spell_casting
    character_fields = CHARACTER_FIELDS.merge(EquipmentSpellsTemplateBuilder.character_fields)
                                       .merge("fields" => CHARACTER_FIELDS["fields"] + spellcaster_fields,
                                              "turn_actions" => TURN_ACTIONS, "spell_casting" => SPELL_CASTING)
                                       .except("creation_steps")
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => character_fields))
    @grom_token.character.update!(sheet: @grom_token.character.sheet.merge("class" => "Mage", "level" => 3),
                                  spells: known_spells)
  end

  def spellcaster_fields
    EquipmentSpellsTemplateBuilder.fields.select { |field| %w[class level].include?(field["key"]) }
  end

  # Always prepared: given by the server, they count in no group of the class (CharacterSpellsValidator), what is
  # tried here is casting them, not choosing them
  def known_spells
    SPELLS.map do |key, name, level, casting_time, concentration|
      { "key" => key, "name" => name, "level" => level, "always_prepared" => true,
        "properties" => { "level" => level, "casting_time" => casting_time, "concentration" => concentration } }
    end
  end

  def cast(spell, slot: nil)
    post game_table_board_token_spell_cast_path(@game_table, @grom_token), params: { spell:, slot: },
                                                                           as: :turbo_stream
  end

  def last_line_of_the_feed
    line = @game_table.chat_messages.last
    [line.event_key, line.event_params.slice("fighter", "spell", "level")]
  end
end
