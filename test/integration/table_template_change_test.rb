require "test_helper"

# A draft prepared with a template (its NPCs, its own catalog entries, the entries turned off) loses that content when
# another template is chosen, after the question of the page; the same template sent again keeps it
class TableTemplateChangeTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email: "gm@example.com", username: "meneuse", password: TEST_PASSWORD, locale: "fr")
    @fantasy = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr")
    @horror = SheetTemplate.create!(name: "Horreur cosmique", locale: "fr")
    @game_table = GameTableCreator.new(user: @user, attributes: { name: "Les Marches du Nord" },
                                       sheet_template: @fantasy).call
    @game_table.characters.create!(kind: :npc, name: "Gobelin")
    @game_table.catalog_entries.create!(kind: "spell", key: "shield", name: "Bouclier de givre")
    @game_table.update!(disabled_catalog_keys: { "spell" => ["fireball"] })
    sign_in @user
  end

  test "the page asks before another template removes what was prepared" do
    get edit_game_table_details_path(@game_table)

    assert_select "[data-controller=template-change-confirm][data-template-change-confirm-question-value^=?]",
                  "Changer de modèle ?"
  end

  test "another template chosen on the first step removes the NPCs, the catalog entries and those turned off" do
    patch game_table_details_path(@game_table),
          params: { game_table: { name: "Les Marches du Nord", sheet_template_id: @horror.id } }

    @game_table.reload
    assert_equal @horror, @game_table.sheet_template
    assert_empty @game_table.npcs
    assert_empty @game_table.catalog_entries
    assert_empty @game_table.disabled_catalog_keys
  end

  test "the same template sent again keeps what was prepared" do
    patch game_table_details_path(@game_table),
          params: { game_table: { name: "Les Marches", sheet_template_id: @fantasy.id } }

    @game_table.reload
    assert_equal 1, @game_table.npcs.count
    assert_equal 1, @game_table.catalog_entries.count
    assert_equal({ "spell" => ["fireball"] }, @game_table.disabled_catalog_keys)
  end

  test "another template chosen in the settings removes what was prepared too" do
    patch game_table_table_setting_path(@game_table, "general"),
          params: { game_table: { name: "Les Marches du Nord", sheet_template_id: @horror.id } },
          headers: { "Accept" => "text/vnd.turbo-stream.html" }

    assert_response :success
    assert_empty @game_table.reload.npcs
    assert_empty @game_table.catalog_entries
  end

  test "a table with nothing prepared changes its template without the question" do
    @game_table.npcs.destroy_all
    @game_table.catalog_entries.destroy_all
    @game_table.update!(disabled_catalog_keys: {})
    get edit_game_table_details_path(@game_table)

    assert_select "[data-controller=template-change-confirm]", count: 0
  end
end
