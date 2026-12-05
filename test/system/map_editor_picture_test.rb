require "application_system_test_case"

# A map of « Mes cartes » that goes on a picture, then back to Draw: its grid and its drawing come back as they were
# before the picture (Anthony's report of 5 December), as long as the editor stays open
class MapEditorPictureTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    floors = (0..19).to_a.product((0..14).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @tavern = game_master.map_templates.create!(name: "Taverne", columns: 20, rows: 15,
                                                layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    @tavern.picture.attach(io: file_fixture("wide.jpg").open, filename: "wide.jpg")
    sign_in_as_game_master
  end

  test "back from a picture to Draw, the grid and the drawing are those from before the picture" do
    visit edit_map_template_path(@tavern)
    wait_for_controller("[data-controller~=map-editor]", "map-editor")
    wait_for_picture_proportions

    find("label", text: "Utiliser une image").click
    # A picture wider than the grid: fewer rows, the drawing cut with them
    wait_for_saved_map([20, 11, 220])
    find("label", text: "Dessiner").click

    wait_for_saved_map([20, 15, 300])
  end

  private

  def sign_in_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  # Read by the editor once the picture is loaded: before, the grid would not follow it
  def wait_for_picture_proportions
    page.document.synchronize do
      ratio = page.evaluate_script(<<~JS)
        window.Stimulus.getControllerForElementAndIdentifier(
          document.querySelector("[data-controller~=map-editor]"), "map-editor").pictureRatio
      JS
      raise Capybara::ExpectationNotMet, "the picture is not loaded yet" unless ratio
    end
  end

  # Columns, rows and floors, as saved
  def wait_for_saved_map(expected)
    saved = nil
    50.times do
      @tavern.reload
      saved = [@tavern.columns, @tavern.rows, @tavern.layout["floors"].size]
      return if saved == expected

      sleep 0.1
    end
    flunk "the map was saved as #{saved}, #{expected} expected"
  end
end
