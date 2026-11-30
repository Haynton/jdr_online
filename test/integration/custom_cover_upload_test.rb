require "test_helper"

# The cover of their own a game master sends for a table (CustomCover): on the first step of the creation and in the
# section General of its settings. The page frames it to 5:2 before sending it; the server refuses any other shape
class CustomCoverUploadTest < ActionDispatch::IntegrationTest
  STREAM_HEADERS = { "Turbo-Frame" => "table_settings", "Accept" => "text/vnd.turbo-stream.html, text/html" }.freeze

  setup do
    @game_master = User.create!(email: "gm@example.com", username: "othna", password: TEST_PASSWORD, locale: "fr")
    @sheet_template = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr",
                                            character_fields: { "fields" => [] })
    sign_in @game_master
  end

  test "a picture of the shape of the covers sent with a new table becomes its cover" do
    post game_tables_path, params: { game_table: new_table_params(custom_cover: picture("cover.jpg")) }

    game_table = GameTable.last
    assert_redirected_to game_table_summary_path(game_table)
    assert_predicate game_table, :custom_cover_chosen?
    assert_predicate game_table.custom_cover, :attached?
  end

  test "a picture of another shape is refused, and the form keeps the cover chosen before" do
    post game_tables_path,
         params: { game_table: new_table_params(cover_image: "dragon", custom_cover: picture("wide.jpg")) }

    assert_response :unprocessable_content
    assert_select "p", text: /2,5 fois plus large que haute/
    assert_select "input[type=radio][value=dragon][checked]"
    assert_equal 0, GameTable.count
  end

  test "the section General saves the picture at once, and shows it" do
    game_table = GameTableCreator.new(user: @game_master, attributes: { name: "Les Marches du Nord" },
                                      sheet_template: @sheet_template).call

    patch game_table_table_setting_path(game_table, "general"),
          params: { game_table: { name: "Les Marches du Nord", cover_image: "custom",
                                  custom_cover: picture("cover.png") } },
          headers: STREAM_HEADERS

    assert_response :success
    assert_equal GameTable::CUSTOM_COVER, game_table.reload.cover_image
    get game_table_table_setting_path(game_table, "general")
    assert_select "[data-custom-cover-target=choice]:not([hidden]) img[src*='active_storage']"
  end

  test "« Mes tables » shows the picture of the table, by its path" do
    game_table = GameTableCreator.new(user: @game_master, attributes: { name: "Les Marches du Nord" },
                                      sheet_template: @sheet_template).call
    game_table.update!(custom_cover: picture("cover.png"))

    get game_tables_path

    assert_select "img[src^='/rails/active_storage/blobs/proxy/']", minimum: 2
  end

  test "« Retirer l'image » in the section General takes the picture away for the default cover" do
    game_table = GameTableCreator.new(user: @game_master, attributes: { name: "Les Marches du Nord" },
                                      sheet_template: @sheet_template).call
    game_table.update!(custom_cover: picture("cover.png"))

    patch game_table_table_setting_path(game_table, "general"),
          params: { game_table: { name: "Les Marches du Nord", cover_image: "sentinelle", remove_custom_cover: "1" } },
          headers: STREAM_HEADERS

    assert_response :success
    assert_not_predicate game_table.reload.custom_cover, :attached?
    assert_equal GameTable::DEFAULT_COVER_IMAGE, game_table.cover_image
  end

  test "the tile that imports a picture comes first in the row of the covers" do
    get new_game_table_path

    assert_select "ul[data-card-row-target=row] > li:first-child[data-controller~=custom-cover]"
  end

  private

  def new_table_params(custom_cover:, cover_image: "sentinelle")
    { name: "L'Ombre du Dragon", cover_image: cover_image, sheet_template_id: @sheet_template.id,
      custom_cover: custom_cover }
  end

  def picture(name)
    fixture_file_upload(name, name.end_with?(".png") ? "image/png" : "image/jpeg")
  end
end
