require "test_helper"

# The rules of a table in the window of its settings (GameTables::TableSettingsController, sections Personnages,
# Progression and AI): the same lines as the former step Settings of the creation, which they replace (decision of 29
# November), and the rules saved from the settings of the game room (GameTables::SettingsController)
class TableSettingsRulesTest < ActionDispatch::IntegrationTest
  LEVELLED_FIELDS = [
    { "key" => "level", "label" => "Niveau", "type" => "number", "from_table" => "starting_level",
      "section" => "Identité" }
  ].freeze
  STREAM_HEADERS = { "Turbo-Frame" => "table_settings", "Accept" => "text/vnd.turbo-stream.html, text/html" }.freeze

  setup do
    @user = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    @levelled = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr",
                                      character_fields: { "fields" => LEVELLED_FIELDS })
    @game_table = GameTableCreator.new(user: @user, attributes: { name: "Les Marches du Nord" },
                                       sheet_template: @levelled).call
    sign_in @user
  end

  test "a template with levels asks the starting level between minus and plus, then whether players choose theirs" do
    get game_table_table_setting_path(@game_table, "characters")

    assert_response :success
    assert_select "[data-controller=number-stepper]" do
      assert_select "input[type=number]#game_table_starting_level[min='1'][max='20'][value='1']" \
                    "[aria-describedby='starting-level-hint']"
      assert_select "button[hidden][aria-label=?]", "Diminuer Niveau de départ"
      assert_select "button[hidden][aria-label=?]", "Augmenter Niveau de départ"
    end
    # Only the name is the label of the switch: the help stays text
    assert_select "label[for=game_table_players_choose_level]", text: "Les joueurs choisissent leur niveau"
    assert_select "input[type=checkbox][role=switch]#game_table_players_choose_level:not([checked])" \
                  "[aria-describedby=players-choose-level-hint]"
    assert_select "p#players-choose-level-hint"
  end

  test "the functions of the AI are announced, disabled, and send nothing" do
    get game_table_table_setting_path(@game_table, "ai")

    assert_select "input[type=checkbox][role=switch][disabled]:not([name])", count: 4
    assert_select "span", text: "Bientôt", count: 4
    assert_select "span#ai-session_summary-label", text: "Résumé de séance"
  end

  test "a template without rules of the game room still has the section « Partie », for the dice typed by hand" do
    get game_table_table_setting_path(@game_table, "general")

    assert_select "nav a", text: "Partie"
    get game_table_table_setting_path(@game_table, "game")
    assert_response :success
    assert_select "#game_table_manual_dice_rolls"
  end

  test "a template whose class offers skills asks whether they are limited, on by default, and saves it" do
    skill_fields = [
      { "key" => "class", "label" => "Classe", "type" => "choice", "section" => "Identité", "options" => ["Rôdeur"],
        "effects" => { "Rôdeur" => { "skill_choices" => { "count" => 1, "from" => ["stealth"] } } } },
      { "key" => "stealth", "label" => "Discrétion", "type" => "bonus", "section" => "Compétences" }
    ]
    @game_table.update!(template_snapshot: { "character_fields" => { "fields" => LEVELLED_FIELDS + skill_fields } })
    get game_table_table_setting_path(@game_table, "characters")

    assert_select "label[for=game_table_limit_skill_choices]", text: "Limiter les compétences au choix de la classe"
    assert_select "input[type=checkbox][role=switch][checked]#game_table_limit_skill_choices" \
                  "[aria-describedby=limit-skill-choices-hint]"

    patch game_table_table_setting_path(@game_table, "characters"),
          params: { game_table: { starting_level: "1", limit_skill_choices: "0" } }, headers: STREAM_HEADERS
    assert_not @game_table.reload.limit_skill_choices
  end

  test "a template with multiclassing asks it in the section Progression, off by default, in its words, and saves it" do
    class_field = { "key" => "class", "label" => "Classe", "type" => "choice", "section" => "Identité",
                    "options" => ["Guerrier"], "effects" => { "Guerrier" => { "hit_die" => 10 } } }
    @levelled.update!(character_fields: { "fields" => LEVELLED_FIELDS + [class_field],
                                          "multiclassing" => { "class_from" => "class", "label" => "Multiclassage",
                                                               "help" => "Une autre classe au passage d'un niveau." } })
    get game_table_table_setting_path(@game_table, "progression")
    assert_select "label[for=game_table_multiclassing]", text: "Multiclassage"
    assert_select "input[type=checkbox][role=switch]#game_table_multiclassing:not([checked])"

    patch game_table_table_setting_path(@game_table, "progression"), params: { game_table: { multiclassing: "1" } },
                                                                      headers: STREAM_HEADERS
    assert @game_table.reload.multiclassing
  end

  test "a template without skills to pick does not ask whether they are limited" do
    get game_table_table_setting_path(@game_table, "characters")

    assert_select "#game_table_limit_skill_choices", count: 0
  end

  test "the switch is saved with the level" do
    patch game_table_table_setting_path(@game_table, "characters"),
          params: { game_table: { starting_level: "2", players_choose_level: "1" } }, headers: STREAM_HEADERS

    assert @game_table.reload.players_choose_level
    assert_equal 2, @game_table.starting_level
  end

  test "a starting level out of bounds is refused" do
    patch game_table_table_setting_path(@game_table, "characters"), params: { game_table: { starting_level: "25" } }

    assert_response :unprocessable_content
    assert_select "input#game_table_starting_level[aria-invalid=true]" \
                  "[aria-describedby='starting-level-error starting-level-hint']"
    assert_equal 1, @game_table.reload.starting_level
  end

  test "a template without levels has no section of the characters nor of their progression" do
    @game_table.use_sheet_template(SheetTemplate.create!(name: "Horreur cosmique", locale: "fr"))
    @game_table.save!
    get game_table_table_setting_path(@game_table, "general")

    assert_select "nav a", text: "Personnages", count: 0
    assert_select "nav a", text: "Progression", count: 0
    assert_select "nav a", text: "Fonctions IA"
  end

  test "the rules saved from the settings of the game room bring back to the room, the window open on them" do
    @game_table.finish_creation!
    patch game_table_settings_path(@game_table), params: { back_to: "game_room", game_table: { starting_level: "4" } }

    assert_redirected_to game_table_path(@game_table, settings: "rules")
    assert_equal "Réglages enregistrés.", flash[:notice]
    assert_equal 4, @game_table.reload.starting_level
  end

  test "a rule changed in the settings of the game room is saved at once, the room left as it is" do
    @game_table.finish_creation!
    patch game_table_settings_path(@game_table),
          params: { back_to: "game_room", game_table: { starting_level: "3" } },
          headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }

    assert_response :success
    assert_select "turbo-stream[action=update][target=game-room-rules-status]", text: "Réglages enregistrés."
    assert_equal 3, @game_table.reload.starting_level
  end
end
