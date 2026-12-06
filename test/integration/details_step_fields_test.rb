require "test_helper"

# The Details step of « Fantasy héroïque »: the height and the weight are numbers, the eyes, the hair and the skin
# lists whose options the template writes, all on the line of the short fields
class DetailsStepFieldsTest < ActionDispatch::IntegrationTest
  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    @game_table = GameTable.new(name: "La Guilde", starting_level: 1, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(game_table: @game_table, kind: :pc, status: :draft,
                                                 creation_step: "details",
                                                 sheet: { "class" => "Guerrier", "background" => "Soldat",
                                                          "level" => 1 })
    sign_in @player
  end

  test "the height is a number field, the eyes a list of the template" do
    get game_table_character_step_path(@game_table, "details")

    assert_select "input[type=number][name='character[sheet][height]'][min='50'][max='300']"
    assert_select "label", text: "Poids (kg)"
    assert_select "select[name='character[sheet][eyes]'] option", text: "Noisette"
    assert_select "select[name='character[sheet][hair]'] option", text: "Roux"
    assert_select "select[name='character[sheet][skin]'] option", text: "Hâlée"
  end

  test "letters typed in the height are refused" do
    patch game_table_character_step_path(@game_table, "details"),
          params: { character: { sheet: { height: "grand", eyes: "Verts" } } }

    assert_response :unprocessable_content
    assert_nil @character.reload.sheet["height"]
  end

  test "a height in centimeters and colors of the lists are kept" do
    patch game_table_character_step_path(@game_table, "details"),
          params: { character: { sheet: { height: "172", eyes: "Verts", hair: "Roux", skin: "Hâlée" } } }

    assert_equal 172, @character.reload.sheet["height"]
    assert_equal %w[Verts Roux Hâlée], @character.sheet.values_at("eyes", "hair", "skin")
  end

  test "the age is a number of years" do
    patch game_table_character_step_path(@game_table, "details"), params: { character: { sheet: { age: "vieux" } } }
    assert_response :unprocessable_content

    patch game_table_character_step_path(@game_table, "details"), params: { character: { sheet: { age: "32" } } }
    assert_equal 32, @character.reload.sheet["age"]
  end

  test "the height keeps within the range of the species and its size" do
    @character.update!(sheet: @character.sheet.merge("species" => "Nain", "size" => "Moyenne"))

    get game_table_character_step_path(@game_table, "details")
    assert_select "input[name='character[sheet][height]'][min='122'][max='152']"

    patch game_table_character_step_path(@game_table, "details"), params: { character: { sheet: { height: "180" } } }
    assert_response :unprocessable_content
    patch game_table_character_step_path(@game_table, "details"), params: { character: { sheet: { height: "140" } } }
    assert_equal 140, @character.reload.sheet["height"]
  end

  test "a small human is shorter than a medium one" do
    @character.update!(sheet: @character.sheet.merge("species" => "Humain", "size" => "Petite"))

    get game_table_character_step_path(@game_table, "details")

    assert_select "input[name='character[sheet][height]'][min='61'][max='122']"
  end

  test "a color the template does not offer is refused" do
    patch game_table_character_step_path(@game_table, "details"),
          params: { character: { sheet: { eyes: "Turquoise" } } }

    assert_response :unprocessable_content
  end

  test "the summary names each color, and shows the height with its label" do
    @character.update!(creation_step: "summary", name: "Lia",
                       sheet: @character.sheet.merge("height" => 172, "eyes" => "Verts", "alignment" => "Neutre bon"))
    get game_table_character_step_path(@game_table, "summary")

    assert_select "p", text: /Neutre bon · Yeux : Verts/
    assert_select "*", text: "Taille (cm)"
  end
end
