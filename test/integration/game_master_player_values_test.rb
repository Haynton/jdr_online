require "test_helper"
require "turbo/broadcastable/test_helper"

# What the game master changes on the sheet of a player's character from its window in the game room (decisions of
# Anthony, 6 December): in « En jeu » the adjustment of its maximum hit points and its hit dice, in « Détails » the
# notes of the game master (no tab « Fiche »: the game master changes no score)
class GameMasterPlayerValuesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    @game_table = GameTable.new(name: "La Crypte", starting_level: 3, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @game_master = User.create!(email: "gm@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(
      game_table: @game_table, kind: :pc, status: :complete, name: "Brunhild",
      sheet: { "class" => "Guerrier", "subclass" => "Champion", "level" => 3, "strength" => 15, "constitution" => 14,
               "hp" => { "current" => 20, "max" => 28 } }
    )
  end

  test "the game master adjusts the maximum hit points: the current ones follow, shared with the table" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character), headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "form[action=?] input[name=adjust][value=max_hp_bonus]",
                  game_table_character_vital_path(@game_table, @character)

    assert_turbo_stream_broadcasts @game_table do
      # Under a lock: a change of the player at the same time is never overwritten
      assert_queries_match(/FOR UPDATE/) do
        patch game_table_character_vital_path(@game_table, @character),
              params: { adjust: "max_hp_bonus", adjust_delta: 5 }, as: :turbo_stream
      end
    end
    assert_equal({ "current" => 25, "max" => 33 }, @character.reload.sheet["hp"])
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-hit-points", text: %r{25/33}

    patch game_table_character_vital_path(@game_table, @character),
          params: { adjust: "max_hp_bonus", adjust_delta: -5 }, as: :turbo_stream
    assert_equal({ "current" => 20, "max" => 28 }, @character.reload.sheet["hp"])
    assert_not @character.sheet.key?("max_hp_bonus")
  end

  test "the bonus to the armour class leaves the hit points as they are, even when their maximum is off" do
    @character.update_columns(sheet: @character.sheet.merge("hp" => { "current" => 20, "max" => 30 }))
    sign_in @game_master

    patch game_table_character_vital_path(@game_table, @character),
          params: { adjust: "armor_class_bonus", adjust_delta: 1 }, as: :turbo_stream

    assert_equal 1, @character.reload.sheet["armor_class_bonus"]
    assert_equal({ "current" => 20, "max" => 30 }, @character.sheet["hp"])
  end

  test "the game master takes a hit die away or gives it back, in « En jeu », shared with the table" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character), headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "form[action=?] input[name=hit_dice_delta][value='-1']",
                  game_table_character_vital_path(@game_table, @character)

    assert_turbo_stream_broadcasts @game_table do
      patch game_table_character_vital_path(@game_table, @character), params: { hit_dice_delta: -1 }, as: :turbo_stream
    end
    assert_equal 2, @character.reload.hit_dice_left
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-hit-dice-left",
                  text: /2 sur 3/

    patch game_table_character_vital_path(@game_table, @character), params: { hit_dice_delta: 1 }, as: :turbo_stream
    assert_equal 3, @character.reload.hit_dice_left
  end

  test "a player never changes their hit dice this way" do
    sign_in @player
    patch game_table_character_vital_path(@game_table, @character), params: { hit_dice_delta: 1 }, as: :turbo_stream

    assert_response :not_found
  end

  test "a player never adjusts their maximum hit points" do
    sign_in @player
    patch game_table_character_vital_path(@game_table, @character),
          params: { adjust: "max_hp_bonus", adjust_delta: 5 }, as: :turbo_stream

    assert_response :not_found
    assert_equal 28, @character.reload.sheet.dig("hp", "max")
  end

  test "the window has no tab « Fiche »: the game master writes their notes at the end of « Détails »" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character, tab: "details"),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "button[role=tab]", text: "Fiche", count: 0
    assert_select "button[role=tab][aria-selected=true]", text: "Détails"
    assert_select "form[action=?] textarea[name=?]", game_table_character_note_path(@game_table, @character),
                  "character_notes[gm_notes]"

    patch game_table_character_note_path(@game_table, @character), params: { character_notes: { gm_notes: "Maudite." } }

    assert_redirected_to game_table_character_sheet_path(@game_table, @character, tab: "details")
    assert_equal "Maudite.", @character.reload.gm_notes

    # From the window: the form alone comes back, morphed in place (the window keeps its scroll)
    patch game_table_character_note_path(@game_table, @character), params: { character_notes: { gm_notes: "Guérie." } },
                                                                   as: :turbo_stream
    assert_select "turbo-stream[action=replace][target=character-notes-form][method=morph] template textarea",
                  text: "Guérie."
    assert_equal "Guérie.", @character.reload.gm_notes
  end

  test "a player never writes nor reads the notes of the game master" do
    @character.update_columns(gm_notes: "Traître.")
    sign_in @player
    patch game_table_character_note_path(@game_table, @character), params: { character_notes: { gm_notes: "Rien." } }
    assert_response :not_found

    sign_in @player
    get game_table_character_sheet_path(@game_table, @character, tab: "details")
    assert_no_match "Traître.", response.body
    assert_equal "Traître.", @character.reload.gm_notes
  end
end
