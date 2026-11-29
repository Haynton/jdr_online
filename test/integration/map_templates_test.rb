require "test_helper"

# « Mes cartes » (MapTemplatesController): a game master creates a map in one click (nothing sent is taken), renames
# it, deletes it. Every permission is checked by the server: only their own maps
class MapTemplatesTest < ActionDispatch::IntegrationTest
  setup do
    @game_master = User.create!(email: "mj@example.com", username: "Morgane", password: TEST_PASSWORD, locale: "fr")
    @other_game_master = User.create!(email: "autre@example.com", username: "Basile", password: TEST_PASSWORD)
    sign_in @game_master
  end

  test "the list starts with the card that creates a map, then my maps only, each a link to its page" do
    tavern = @game_master.map_templates.create!(name: "La taverne", columns: 20, rows: 15)
    @other_game_master.map_templates.create!(name: "Le donjon de Basile")
    get map_templates_path

    assert_response :success
    assert_select "main h1", text: "Mes cartes"
    assert_select "section[aria-labelledby=own-maps-title]" do
      assert_select "li:first-child form[action=?][method=post] button", map_templates_path, text: /Créer une carte/
      assert_select "li a[href=?]", edit_map_template_path(tavern), text: /La taverne.*20 × 15 cases/m
    end
    assert_select "li", text: /Basile/, count: 0
    assert_select "#side-nav a[href=?][aria-current=page]", map_templates_path, text: /Mes cartes/
  end

  test "the map changed last comes first, right after the card that creates a map" do
    older = @game_master.map_templates.create!(name: "Ancienne", updated_at: 2.days.ago)
    @game_master.map_templates.create!(name: "Récente", updated_at: 1.day.ago)
    older.update!(layout: MapTemplate::BLANK_LAYOUT.merge("floors" => { "1,1" => "room" }))
    get map_templates_path

    assert_select "section[aria-labelledby=own-maps-title] li:nth-child(2)", text: /Ancienne/
    assert_select "section[aria-labelledby=own-maps-title] li:nth-child(3)", text: /Récente/
  end

  test "a card shows the preview of its map once something is drawn, the map icon before" do
    drawn = @game_master.map_templates.create!(name: "La taverne")
    drawn.update!(layout: MapTemplate::BLANK_LAYOUT.merge("floors" => { "1,1" => "room" }))
    @game_master.map_templates.create!(name: "Vide")
    get map_templates_path

    assert_select "li a[href=?] svg[data-controller=map-preview][data-map-preview-columns-value='28']",
                  edit_map_template_path(drawn)
    assert_select "li a[href=?] svg[data-controller=map-preview]", edit_map_template_path(MapTemplate.last), count: 0
  end

  test "« Créer une carte » makes a map named « Nouvelle carte », of the default size, and opens its editor" do
    assert_difference -> { @game_master.map_templates.count }, 1 do
      post map_templates_path, params: { map_template: { name: "Ignoré", columns: "5", layout: "{}" } }
    end

    map_template = MapTemplate.last
    assert_redirected_to edit_map_template_path(map_template)
    assert_equal ["Nouvelle carte", 28, 21], [map_template.name, map_template.columns, map_template.rows]
    assert_equal MapTemplate::BLANK_LAYOUT, map_template.layout
  end

  test "three maps ready to use start a map of my own, with their grid and their drawing" do
    get map_templates_path
    assert_select "section[aria-labelledby=preset-maps-title] form[action=?] input[name=preset]", map_templates_path,
                  count: MapPresets::OFFERED_KEYS.size
    assert_select "button[aria-label=?]", "Créer une carte d'après « Le manoir mystérieux »"

    manor = MapPresets.find("manor")
    assert_difference("@game_master.map_templates.count") { post map_templates_path, params: { preset: "manor" } }
    map_template = @game_master.map_templates.order(:id).last
    assert_equal ["Le manoir mystérieux", manor.columns, manor.rows], map_template.values_at(:name, :columns, :rows)
    assert_equal manor.layout["floors"], map_template.layout["floors"]
    assert_redirected_to edit_map_template_path(map_template)

    # A map ready to use that is not offered, or unknown: an empty map
    post map_templates_path, params: { preset: "camp" }
    assert_equal "Nouvelle carte", @game_master.map_templates.order(:id).last.name
  end

  test "renaming keeps the grid and the drawing; a blank name is refused" do
    map_template = @game_master.map_templates.create!(name: "La taverne")

    patch map_template_path(map_template), params: { map_template: { name: "L'auberge", columns: "40" } }
    assert_redirected_to edit_map_template_path(map_template)
    assert_equal ["L'auberge", 28], [map_template.reload.name, map_template.columns]

    patch map_template_path(map_template), params: { map_template: { name: "" } }
    assert_response :unprocessable_content
    assert_select "main h1", text: "L'auberge"
    assert_select "header input[name='map_template[name]'][aria-invalid=true][aria-describedby=map-name-error]"
    assert_select "header #map-name-error", text: /doit être rempli/
  end

  test "deleting a map from its card of my maps, after a question, takes it out of them" do
    map_template = @game_master.map_templates.create!(name: "La taverne")
    get map_templates_path
    # Beside the link of the card, not in it (a button in a link is not allowed)
    assert_select "li form[action=?] button[aria-label=?][data-turbo-confirm][data-confirm-variant=danger]",
                  map_template_path(map_template), "Supprimer La taverne"
    assert_select "li a form", count: 0

    assert_difference -> { MapTemplate.count }, -1 do
      delete map_template_path(map_template)
    end
    assert_redirected_to map_templates_path
  end

  test "the map of another game master is not found" do
    map_of_another = @other_game_master.map_templates.create!(name: "Le donjon de Basile")

    assert_not_found { get edit_map_template_path(map_of_another) }
    assert_not_found { patch map_template_path(map_of_another), params: { map_template: { name: "À moi" } } }
    assert_not_found { delete map_template_path(map_of_another) }
    assert_equal "Le donjon de Basile", map_of_another.reload.name
  end

  test "a visitor is sent to the login" do
    sign_out @game_master
    get map_templates_path

    assert_redirected_to new_user_session_path
  end

  private

  # sign_in of Devise signs in the next request only, and a 404 does not save the session: sign in again after it
  def assert_not_found
    yield
    assert_response :not_found
    sign_in @game_master
  end
end
