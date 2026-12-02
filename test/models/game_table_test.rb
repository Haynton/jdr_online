require "test_helper"

class GameTableTest < ActiveSupport::TestCase
  test "a table with a name is valid, even without a description" do
    assert GameTable.new(name: "Les Marches du Nord").valid?
  end

  test "a line break or spaces typed in the name are taken away" do
    assert_equal "Le troubadour du matin", GameTable.new(name: "  Le troubadour\r\ndu  matin ").name
  end

  test "a table needs a name" do
    game_table = GameTable.new(name: "")

    assert game_table.tap(&:validate).errors.of_kind?(:name, :blank)
  end

  test "a name of 41 characters is the longest accepted" do
    assert GameTable.new(name: "Les ballades du troubadour du contrefais.").valid?
    game_table = GameTable.new(name: "a" * (GameTable::NAME_MAX_LENGTH + 1))

    assert game_table.tap(&:validate).errors.of_kind?(:name, :too_long)
  end

  test "a new table gets the default cover" do
    assert_equal GameTable::DEFAULT_COVER_IMAGE, GameTable.new.cover_image
  end

  test "a new table is a draft until it gets another status" do
    game_table = GameTable.new

    assert game_table.draft?
    game_table.status = "active"
    assert_not game_table.draft?
  end

  test "a new table starts at level 1" do
    assert_equal 1, GameTable.new.starting_level
  end

  test "a starting level from 1 to 20 is accepted" do
    [GameTable::STARTING_LEVELS.min, GameTable::STARTING_LEVELS.max].each do |starting_level|
      assert GameTable.new(name: "Les Marches du Nord", starting_level: starting_level).valid?
    end
  end

  test "a starting level below 1 or above 20 is refused" do
    [0, 21, nil].each do |starting_level|
      game_table = GameTable.new(name: "Les Marches du Nord", starting_level: starting_level)

      assert game_table.tap(&:validate).errors.of_kind?(:starting_level, :inclusion)
    end
  end

  test "the database refuses a starting level outside 1 to 20 too" do
    game_table = GameTable.create!(name: "Les Marches du Nord")

    assert_raises(ActiveRecord::StatementInvalid) { game_table.update_column(:starting_level, 21) }
  end

  test "a cover outside the images of the app is refused" do
    game_table = GameTable.new(name: "Les Marches du Nord", cover_image: "../../secret")

    assert game_table.tap(&:validate).errors.of_kind?(:cover_image, :inclusion)
  end

  test "every cover of the list has its image in the assets" do
    GameTable::COVER_IMAGES.each do |cover_image|
      image_file = Rails.root.join("app/assets/images", GameTable.cover_image_path(cover_image))

      assert image_file.exist?, "missing #{image_file}"
    end
  end

  test "every image of the covers folder is in the list, with a theme" do
    image_names = Rails.root.glob("app/assets/images/covers/*.webp").map { |image_file| image_file.basename(".webp").to_s }

    assert_equal image_names.sort, GameTable::COVER_IMAGES.sort
    assert_equal %w[fantasy horror science_fiction], GameTable::COVER_THEME_NAMES
  end

  test "the players count leaves out the game master" do
    game_table = GameTable.create!(name: "Les Marches du Nord")
    game_table.participations.create!(user: create_user, role: :game_master)

    assert_equal 0, game_table.players_count
  end

  test "deleting a table deletes its participations" do
    game_table = GameTable.create!(name: "Les Marches du Nord")
    game_table.participations.create!(user: create_user, role: :game_master)

    assert_difference("Participation.count", -1) { game_table.destroy }
  end

  test "the first step of the creation asks for a sheet template" do
    game_table = GameTable.new(name: "Les Marches du Nord")

    assert game_table.valid?
    assert_not game_table.valid?(:details)
    assert game_table.errors.of_kind?(:sheet_template, :blank)
  end

  test "choosing a template copies it into the table" do
    sheet_template = SheetTemplate.new(name: "Fantasy", locale: "fr",
                                       character_fields: { "fields" => [{ "key" => "hp" }] })
    game_table = GameTable.new(name: "Les Marches du Nord")

    game_table.use_sheet_template(sheet_template)

    assert_equal sheet_template, game_table.sheet_template
    assert_equal sheet_template.snapshot, game_table.template_snapshot
  end

  test "a table plays in the language of its template, which follows the template chosen on a draft" do
    game_table = GameTable.new(name: "Les Marches du Nord")

    game_table.use_sheet_template(SheetTemplate.new(name: "Fantasy", locale: "fr"))
    assert_equal "fr", game_table.locale

    game_table.use_sheet_template(SheetTemplate.new(name: "Fantasy", locale: "en"))
    assert_equal "en", game_table.locale

    game_table.use_sheet_template(nil)
    assert_nil game_table.locale
  end

  test "the first step of the creation asks for a language of the app along with the template" do
    game_table = GameTable.new(name: "Les Marches du Nord", sheet_template: SheetTemplate.new(name: "Fantasy"))

    assert_not game_table.valid?(:details)
    assert game_table.errors.of_kind?(:locale, :inclusion)
    assert game_table.valid?
  end

  test "a table reads the conditions of its template as it is now, its copy once the template is deleted" do
    poisoned = { "key" => "poisoned", "label" => "Empoisonné" }
    prone = { "key" => "prone", "label" => "À terre" }
    sheet_template = SheetTemplate.new(name: "Fantasy", locale: "fr", character_fields: { "conditions" => [poisoned] })
    game_table = GameTable.new(name: "Les Marches du Nord")
    game_table.use_sheet_template(sheet_template)

    sheet_template.character_fields = { "conditions" => [poisoned, prone] }
    assert_equal [poisoned, prone], game_table.conditions

    game_table.sheet_template = nil
    assert_equal [poisoned], game_table.conditions
    assert_equal [], GameTable.new(name: "Sans modèle").conditions
  end

  test "a table reads the length of a cell of its template as it is now, nothing when the template says none" do
    sheet_template = SheetTemplate.new(name: "Fantasy", locale: "fr",
                                       character_fields: { "grid" => { "cell_length" => 1.5, "unit" => "m" } })
    game_table = GameTable.new(name: "Les Marches du Nord")
    game_table.use_sheet_template(sheet_template)

    assert_equal({ "cell_length" => 1.5, "unit" => "m" }, game_table.grid)
    assert_equal({}, GameTable.new(name: "Sans modèle").grid)
  end

  test "a table without a template has an empty copy" do
    game_table = GameTable.new(name: "Les Marches du Nord", template_snapshot: { "character_fields" => {} })

    game_table.use_sheet_template(nil)

    assert_equal({}, game_table.template_snapshot)
  end

  test "a new table gets its own invitation token" do
    first_table = GameTable.create!(name: "Les Marches du Nord")
    second_table = GameTable.create!(name: "L'Ombre du Dragon")

    assert first_table.invite_token.present?
    assert_not_equal first_table.invite_token, second_table.invite_token
  end

  test "the three steps follow each other, the invitation then « Préparer ma campagne »" do
    assert_equal %w[details summary preparation], GameTable::CREATION_STEPS
    assert_equal "summary", GameTable.next_creation_step("details")
    assert_equal "preparation", GameTable.next_creation_step("summary")
    assert_nil GameTable.next_creation_step("preparation")
  end

  test "the creation is taken up at the step reached" do
    game_table = GameTable.create!(name: "Les Marches du Nord")
    assert_equal "details", game_table.resume_creation_step

    game_table.reach_creation_step("summary")
    assert_equal "summary", game_table.resume_creation_step

    game_table.reach_creation_step("preparation")
    assert_equal "preparation", game_table.resume_creation_step
  end

  test "a draft saved past the last step is taken up at « Préparer ma campagne »" do
    game_table = GameTable.create!(name: "Les Marches du Nord", creation_step: GameTable::CREATION_STEPS.size + 1)

    assert_equal "preparation", game_table.resume_creation_step
  end

  test "taking up an earlier step keeps the progress made" do
    game_table = GameTable.create!(name: "Les Marches du Nord")
    game_table.reach_creation_step("summary")

    game_table.reach_creation_step("details")

    assert_equal "summary", game_table.resume_creation_step
  end

  test "finishing the creation makes the table ready" do
    game_table = GameTable.create!(name: "Les Marches du Nord")

    game_table.finish_creation!

    assert_not game_table.draft?
    assert_equal GameTable::READY_STATUS, game_table.status
  end

  private

  def create_user
    User.create!(email: "game.master@example.com", username: "game_master", password: TEST_PASSWORD)
  end
end
