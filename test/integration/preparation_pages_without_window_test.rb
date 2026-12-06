require "test_helper"

# The pages of « Préparer ma campagne » that open in a window (an NPC, the bestiary, an entry of the catalog, the whole
# catalog, a map), opened directly or without JavaScript: a page of the step « Préparer ma campagne ». They named
# steps removed by the creation in three steps (npcs, catalog, maps), and failed on the band of the steps
class PreparationPagesWithoutWindowTest < ActionDispatch::IntegrationTest
  NPC_FIELDS = [{ "key" => "challenge", "label" => "Facteur de puissance", "type" => "choice",
                  "options" => %w[0 1], "section" => "Identité" }].freeze

  setup do
    @game_master = User.create!(email: "gm@example.com", username: "othna", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(npc_fields: { "fields" => NPC_FIELDS })
    sheet_template.catalog_entries.create!(kind: "monster", key: "wolf", name: "Loup",
                                           properties: { "challenge" => "0" })
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "La Crypte" },
                                       sheet_template: sheet_template).call
    sign_in @game_master
  end

  test "an NPC opened directly is a page of the step « Préparer ma campagne »" do
    wolf = Catalogs::CreatureCopier.new(@game_table).call("wolf").sole

    get new_game_table_npc_path(@game_table)
    assert_page_of_the_preparation

    get edit_game_table_npc_path(@game_table, wolf)
    assert_page_of_the_preparation
  end

  test "the bestiary opened directly is a page of the step « Préparer ma campagne »" do
    get game_table_bestiary_path(@game_table)

    assert_page_of_the_preparation
  end

  test "the catalog and a new entry opened directly are pages of the step « Préparer ma campagne »" do
    get game_table_catalog_picker_path(@game_table, kind: "spell")
    assert_page_of_the_preparation

    get new_game_table_catalog_entry_path(@game_table, kind: "spell")
    assert_page_of_the_preparation
  end

  test "a new map opened directly is a page of the step « Préparer ma campagne »" do
    get new_game_table_game_map_path(@game_table)

    assert_page_of_the_preparation
  end

  private

  def assert_page_of_the_preparation
    assert_response :success
    assert_select "[aria-current=step]", text: /Préparer ma campagne/
  end
end
