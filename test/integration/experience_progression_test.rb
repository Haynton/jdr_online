require "test_helper"
require "turbo/broadcastable/test_helper"

# How the characters gain their levels (decision of 29 November, SRD 5.2.1): the game master picks the way of the
# template at the step Settings, the experience points by default. With them, the game master gives points from the
# quick sheet of a character, written in the chat; once they reach the next level, the game master is told and still
# gives the level. At the milestones of the story, no points at all
class ExperienceProgressionTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  FIELDS = [
    { "key" => "level", "label" => "Niveau", "type" => "number", "from_table" => "starting_level", "min" => 1,
      "max" => 20, "section" => "Fiche" }
  ].freeze
  PROGRESSION = [
    { "type" => "experience", "label" => "Points d'expérience", "help" => "Le MJ donne des points.",
      "points_label" => "Points d'expérience" },
    { "type" => "milestones", "label" => "Étapes de l'histoire", "help" => "Le MJ donne le niveau." }
  ].freeze
  THRESHOLDS = [{ "level" => 1, "experience" => 0, "proficiency_bonus" => 2 },
                { "level" => 2, "experience" => 300, "proficiency_bonus" => 2 }].freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    template = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr", level_thresholds: THRESHOLDS,
                                     character_fields: { "fields" => FIELDS, "progression_methods" => PROGRESSION })
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: template,
                                    template_snapshot: template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                                 sheet: { "level" => 1 })
  end

  test "the game master picks the progression in the window of the settings, the experience points by default" do
    sign_in @game_master
    get game_table_table_setting_path(@game_table, "progression")

    assert_select "select#game_table_progression_method_choice" do
      assert_select "option[selected]", text: "Points d'expérience"
      assert_select "option", text: "Étapes de l'histoire"
      assert_select "option", text: "Au choix du joueur", count: 0
    end

    patch game_table_table_setting_path(@game_table, "progression"),
          params: { game_table: { progression_method_choice: "milestones" } }
    assert_equal "milestones", @game_table.reload.progression_method_choice
    assert_not @game_table.counts_experience?

    # The player's choice is no way of this rule: refused, the table keeps its choice
    patch game_table_settings_path(@game_table),
          params: { game_table: { starting_level: "1", progression_method_choice: "player_choice" } }
    assert_equal "milestones", @game_table.reload.progression_method_choice
  end

  test "the game master gives points from the window of the character, written in the chat of the game master only" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "form[action=?] input[name=amount][value='100']",
                  game_table_experience_gift_path(@game_table, character_id: @character.id)
    assert_select "p", text: "0 sur 300"

    players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      post game_table_experience_gift_path(@game_table, character_id: @character.id), params: { amount: 120 },
                                                                                      as: :turbo_stream
    end

    assert_equal 120, @character.reload.experience_points
    assert_predicate ChatMessage.last, :game_master_only?
    assert_equal({ "character" => "Aria", "count" => 120 }, ChatMessage.last.event_params)
    # Nothing to the table: the players never see their points
    assert_empty players_broadcasts
    # Its points alone drawn again in the window, the amount kept, never the whole room
    assert_select "turbo-stream[action=update][target=character-#{@character.id}-level-grant][method=morph]" \
                  " template input[name=amount][value='120']"
    assert_select "turbo-stream[action=refresh]", count: 0
  end

  test "the game master takes points away, never below 0, written in the chat of the game master only" do
    @character.update!(experience_points: 80)
    sign_in @game_master

    post game_table_experience_gift_path(@game_table, character_id: @character.id),
         params: { amount: 50, direction: "take" }, as: :turbo_stream
    assert_equal 30, @character.reload.experience_points
    post game_table_experience_gift_path(@game_table, character_id: @character.id),
         params: { amount: 50, direction: "take" }, as: :turbo_stream
    assert_equal 0, @character.reload.experience_points
    assert_equal ["experience_taken", 30], [ChatMessage.last.event_key, ChatMessage.last.event_params["count"]]

    # At 0, nothing is taken nor written, and the window comes back as it was
    assert_no_difference -> { ChatMessage.count } do
      post game_table_experience_gift_path(@game_table, character_id: @character.id),
           params: { amount: 50, direction: "take" }, headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    end
    assert_redirected_to game_table_character_sheet_path(@game_table, @character, experience_step: 50)
  end

  test "from the window of the sheet, the window comes back with the step kept" do
    sign_in @game_master
    post game_table_experience_gift_path(@game_table, character_id: @character.id),
         params: { amount: 200 }, headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }

    assert_redirected_to game_table_character_sheet_path(@game_table, @character, experience_step: 200)
    follow_redirect! headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "input[name=amount][value='200']"
  end

  test "once the points reach the next level, the game master is told and still gives the level" do
    @character.update!(experience_points: 350)
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }

    assert_select "p", text: "Niveau 2 atteint."
    assert_select "form[action=?] button.border-chosen-line",
                  game_table_level_grant_path(@game_table, character_id: @character.id)
    assert_nil @character.reload.level_up_to
  end

  test "the player never sees their points, nor the level they reach, nor the line of the chat" do
    @character.update!(experience_points: 300)
    ChatMessage.record_event(@game_table, :experience_given, game_master_only: true, character: "Aria", count: 300)
    sign_in @player
    get game_table_path(@game_table)

    assert_select "body", text: /Points d'expérience|300 sur 300|Niveau 2 atteint/, count: 0
    assert_select "form[action=?]", game_table_experience_gift_path(@game_table, character_id: @character.id), count: 0
  end

  test "a table made before the progression counts the points too: its copy of the template says nothing of it" do
    older_copy = @game_table.template_snapshot.merge("character_fields" => { "fields" => FIELDS })
    @game_table.update!(template_snapshot: older_copy)
    sign_in @game_master

    post game_table_experience_gift_path(@game_table, character_id: @character.id), params: { amount: 120 }

    assert_equal 120, @character.reload.experience_points
  end

  test "at the milestones of the story, no points: nothing shown, nothing given" do
    @game_table.update!(progression_method_choice: "milestones")
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "p", text: "0 sur 300", count: 0

    post game_table_experience_gift_path(@game_table, character_id: @character.id), params: { amount: 120 }
    assert_response :not_found
    assert_equal 0, @character.reload.experience_points
  end

  test "a player never gives points, and the game master gives at least one" do
    sign_in @player
    post game_table_experience_gift_path(@game_table, character_id: @character.id), params: { amount: 120 }
    assert_response :not_found

    sign_in @game_master
    post game_table_experience_gift_path(@game_table, character_id: @character.id), params: { amount: 0 }
    assert_response :unprocessable_content
    assert_equal 0, @character.reload.experience_points
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
