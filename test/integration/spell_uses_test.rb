require "test_helper"

# The deck of spells of a player out of a fight (decision of Anthony, 4 December: « Sorts » of the card shows their
# spells as cards, « Utiliser » on the back of one): no action of a turn, the slot chosen (its level or higher), the
# concentration, a line in the feed the game master may undo (TurnSpells::NarrationCast,
# GameTables::SpellUsesController, FeedUndos::SpellCast)
class SpellUsesTest < ActionDispatch::IntegrationTest
  include SpellDeckFrame
  include TurnAttackBoard

  TURN_ACTIONS = [{ "key" => "action", "label" => "Action" },
                  { "key" => "bonus_action", "label" => "Action bonus" }].freeze
  SPELL_CASTING = { "casting_time_from" => "casting_time", "concentration_from" => "concentration",
                    "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" },
                                        { "casting_time" => "Action bonus", "turn_action" => "bonus_action" }] }.freeze
  # [key, name, level, casting time, concentration]
  SPELLS = [["fire-bolt", "Trait de feu", 0, "Action", false],
            ["magic-missile", "Projectile magique", 1, "Action", false],
            ["bless", "Bénédiction", 1, "Action", true],
            ["misty-step", "Foulée brumeuse", 2, "Action bonus", false]].freeze

  setup do
    build_the_table
    declare_the_spell_casting
    sign_in @player
    @grom = @grom_token.character
  end

  test "the card of the player offers the deck of their spells, one pile a level, and the band of the levels" do
    get game_table_path(@game_table)
    assert_select "##{PlayerTurnCardsHelper::CARD_ID} ##{SpellDecksHelper::DECK_ID}[hidden] turbo-frame[src=?]",
                  game_table_spell_deck_path(@game_table, character_id: @grom.id)
    assert_select "##{PlayerTurnCardsHelper::CARD_ID} button[aria-controls=#{SpellDecksHelper::DECK_ID}]"
    assert_select "button[data-spell-deck-target=card]", count: 0, message: "the cards wait for the deck to open"

    open_the_room_and_its_spell_deck

    assert_select "turbo-frame##{SpellDecksHelper::CONTENT_FRAME_ID}" do
      assert_select "button[data-spell-deck-target=card]", count: SPELLS.size
      assert_select "ol[data-spell-deck-target=pile][data-level='2'][hidden] button[data-key=misty-step]"
      assert_select "form[action=?] input[name=slot][data-level]", game_table_spell_use_path(@game_table), count: 3
      assert_select "input[name=slot][data-level='0'][value=''][checked]"
      assert_select "label[title=?]", "Sorts mineurs"
      assert_select "label[title=?]", "Niveau 1 : 4 sur 4"
      assert_select "article#spell-deck-card-bless button[name=spell][value=bless]", text: /Utiliser/
    end
  end

  test "a cantrip spends nothing; a spell spends the slot chosen; both written in the feed, no action of a turn" do
    use("fire-bolt")
    assert_response :ok
    assert_empty @grom.reload.spell_slots_used
    assert_equal ["spell_cast", { "fighter" => "Grom", "spell" => "Trait de feu" }], last_line_of_the_feed
    assert_select "turbo-stream[action=replace][target=#{SpellDecksHelper::DECK_ID}]"

    use("magic-missile", slot: "2")
    assert_response :ok
    assert_equal({ "2" => 1 }, @grom.reload.spell_slots_used)
    assert_equal ["spell_cast_with_slot", { "fighter" => "Grom", "spell" => "Projectile magique", "level" => 2 }],
                 last_line_of_the_feed
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "a spell of concentration ends the one held" do
    @grom.update!(concentration_spell: "Flou")

    use("bless", slot: "1")

    assert_equal "Bénédiction", @grom.reload.concentration_spell
    lines = @game_table.chat_messages.last(2).map(&:event_key)
    assert_equal %w[concentration_ended spell_cast_with_slot], lines
  end

  test "a slot too low, a turn by turn running, or the game master: nothing" do
    use("misty-step", slot: "1")
    assert_response :unprocessable_content
    assert_select "article#spell-deck-card-misty-step:not([hidden]) [role=alert]"

    start_the_turns
    use("fire-bolt")
    assert_response :unprocessable_content
    assert_empty @game_table.chat_messages

    sign_in @game_master
    use("fire-bolt")
    assert_response :not_found
  end

  test "the game master undoes a spell used out of a fight: its slot and the concentration come back" do
    @grom.update!(concentration_spell: "Flou")
    use("bless", slot: "1")
    line = @game_table.chat_messages.last
    assert FeedUndos.offered?(line)
    assert_equal "game_rooms.chat.undo.spell_cast.narration_slot_concentration", FeedUndos::SpellCast.question(line).first

    sign_in @game_master
    post game_table_chat_message_undoing_path(@game_table, line), as: :turbo_stream

    assert_response :ok
    assert_equal 0, @grom.reload.spell_slots_used["1"].to_i
    assert_equal "Flou", @grom.concentration_spell
  end

  private

  # Grom is a mage of level 3 (4 slots of level 1, 2 of level 2) who knows the spells above, always prepared
  def declare_the_spell_casting
    character_fields = CHARACTER_FIELDS.merge(EquipmentSpellsTemplateBuilder.character_fields)
                                       .merge("fields" => CHARACTER_FIELDS["fields"] + spellcaster_fields,
                                              "turn_actions" => TURN_ACTIONS,
                                              "spell_casting" => SPELL_CASTING)
                                       .except("creation_steps")
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => character_fields))
    @grom_token.character.update!(sheet: @grom_token.character.sheet.merge("class" => "Mage", "level" => 3),
                                  spells: known_spells)
  end

  def spellcaster_fields
    EquipmentSpellsTemplateBuilder.fields.select { |field| %w[class level].include?(field["key"]) }
  end

  def known_spells
    SPELLS.map do |key, name, level, casting_time, concentration|
      { "key" => key, "name" => name, "level" => level, "always_prepared" => true,
        "properties" => { "level" => level, "casting_time" => casting_time, "concentration" => concentration } }
    end
  end

  def use(spell, slot: nil)
    post game_table_spell_use_path(@game_table), params: { spell:, slot: }, as: :turbo_stream
  end

  def last_line_of_the_feed
    line = @game_table.chat_messages.last
    [line.event_key, line.event_params.slice("fighter", "spell", "level")]
  end
end
