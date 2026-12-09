require "test_helper"
require "turbo/broadcastable/test_helper"

# The saving throw of a player's character hurt by a creature while it concentrates (decision of Anthony, 5 December;
# RollRequests::ConcentrationSave): asked by the server with the field and the difficulty the template declares, its
# failure ends the concentration (RollRequests::ConcentrationLoss); at 0 hit points, it ends without a roll
class ConcentrationSavesTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard
  include Turbo::Broadcastable::TestHelper

  ATTACKS = [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants" }].freeze
  CONCENTRATION_SAVE = { "field" => "constitution_save", "minimum" => 10, "damage_divisor" => 2,
                         "maximum" => 30 }.freeze

  setup do
    build_the_table
    give_grom_a_constitution_save
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => ATTACKS))
    sign_in @game_master
  end

  test "hurt while concentrating, Grom is asked his saving throw, DC 10 for a small damage" do
    roll_the_damage

    request = @game_table.roll_requests.last
    assert request.concentration?
    assert_equal ["constitution_save", 10, [grom.participation_id]],
                 [request.field_key, request.difficulty, request.answers.map(&:participation_id)]
    assert_equal %w[creature_damage_dealt told_creature_hit roll_asked],
                 @game_table.chat_messages.order(:id).last(3).map(&:event_key)
    # The answer appends them all, in their order: a line received live first would otherwise move under the next one
    appended = css_select("turbo-stream[action=append][target=#{ChatMessage::FEED_TARGET}]").map(&:text)
    assert_equal 3, appended.size
    assert_match(/perd/, appended.first)
  end

  test "half of a big damage, never over the maximum" do
    spell_casting = @game_table.spell_casting

    assert_equal [10, 13, 30], [7, 26, 100].map { |damage| spell_casting.concentration_save_difficulty(damage) }
  end

  test "his saving throw failed, the concentration ends; succeeded, it stays" do
    roll_the_damage
    answer = @game_table.roll_requests.last.answers.first

    RollRequests::AnswerRoller.new(grom.participation, answer, random: FixedDice.new(1)).call

    assert_nil grom.concentration_spell
    assert_equal "concentration_ended", @game_table.chat_messages.last.event_key
  end

  test "the window of Grom says why and the difficulty; reached, it keeps the concentration and says so" do
    roll_the_damage
    answer = @game_table.roll_requests.last.answers.first
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-roll-request", text: /Garder votre concentration.*DD 10/m

    broadcasts = capture_turbo_stream_broadcasts([@game_table, grom.participation]) do
      RollRequests::AnswerRoller.new(grom.participation, answer, random: FixedDice.new(20)).call
    end

    assert_equal "Bénédiction", grom.concentration_spell
    kept = @game_table.in_its_language { I18n.t("game_rooms.roll_request_prompt.concentration_kept") }
    assert(broadcasts.any? { |stream| stream.to_html.include?(kept) })
  end

  test "fallen to 0 hit points, the concentration ends at once, without a roll" do
    grom.update!(sheet: grom.sheet.merge("hp" => { "current" => 2, "max" => 20 }))

    roll_the_damage

    assert_nil grom.concentration_spell
    assert_empty @game_table.roll_requests
  end

  test "an option that gives the advantage asks the saving throw in that mode" do
    character = grom
    def character.concentration_save_mode_key = "disadvantage"

    RollRequests::ConcentrationSave.new(character => 8).call

    assert_equal "disadvantage", @game_table.roll_requests.last.mode_key
  end

  test "brought to 0 hit points by hand, the concentration ends at once" do
    patch game_table_character_vital_path(@game_table, grom), params: { hit_points_delta: -19 }, as: :turbo_stream
    assert_equal "Bénédiction", grom.concentration_spell

    patch game_table_character_vital_path(@game_table, grom), params: { hit_points_delta: -1 }, as: :turbo_stream

    assert_response :ok
    assert_nil grom.concentration_spell
    assert_equal "concentration_ended", @game_table.chat_messages.last.event_key
  end

  test "a roll of the game master with the same field never ends the concentration" do
    request = RollRequests::Sender.new(@game_table.participations.game_master.first,
                                       { participation_ids: [grom.participation_id], field_key: "constitution_save",
                                         difficulty: 15 }).call

    RollRequests::AnswerRoller.new(grom.participation, request.answers.first, random: FixedDice.new(1)).call

    assert_equal "Bénédiction", grom.concentration_spell
  end

  test "without concentration, or a template that asks no saving throw, nothing is asked" do
    grom.update!(concentration_spell: nil)
    roll_the_damage
    assert_empty @game_table.roll_requests

    grom.update!(concentration_spell: "Bénédiction")
    snapshot = @game_table.template_snapshot
    fields = snapshot["character_fields"].merge("spell_casting" => {})
    @game_table.update!(template_snapshot: snapshot.merge("character_fields" => fields))
    roll_the_damage
    assert_empty @game_table.roll_requests
  end

  private

  def grom
    @grom_token.character.reload
  end

  def roll_the_damage
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 0, part: "damage", target: @grom_token.id, from: "window" }, as: :turbo_stream
    assert_response :ok
  end

  def give_grom_a_constitution_save
    @game_table.update!(template_snapshot: { "character_fields" => character_fields, "npc_fields" => npc_fields })
    @grom_token.character.update!(concentration_spell: "Bénédiction",
                                  sheet: @grom_token.character.sheet.merge("constitution" => 12,
                                                                           "hp" => { "current" => 20, "max" => 20 }))
  end

  def character_fields
    fields = CHARACTER_FIELDS["fields"] + [
      { "key" => "constitution", "label" => "Constitution", "type" => "ability", "modifier" => "half_above_ten" },
      { "key" => "constitution_save", "label" => "Sauvegarde de Constitution", "type" => "bonus",
        "based_on" => "constitution", "section" => "Jets de sauvegarde" },
      { "key" => "hp", "label" => "PV", "type" => "resource", "receives_damage" => true }
    ]
    CHARACTER_FIELDS.merge("fields" => fields, "spell_casting" => { "concentration_save" => CONCENTRATION_SAVE },
                           "dice_rolls" => CHARACTER_FIELDS["dice_rolls"].merge("checks" => { "sides" => 20 }))
  end

  def npc_fields
    { "fields" => NPC_FIELDS["fields"] + [{ "key" => "attacks", "label" => "Attaques", "type" => "attacks" }] }
  end
end
