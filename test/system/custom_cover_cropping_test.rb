require "application_system_test_case"

# The cover of their own a game master gives a new table (CustomCover): a picture of any shape is framed in the
# window of avatar_cropper_controller.js, then sent in the shape of the covers of the app, 1600 x 640
class CustomCoverCroppingTest < ApplicationSystemTestCase
  setup do
    User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @sheet_template = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr",
                                            character_fields: { "fields" => [] })
  end

  # A picture of 16:9 drawn by the page, dropped as a file would be from the desktop (drop_picture_on)
  DROP_A_PICTURE = <<~JS.freeze
    const frame = document.querySelector(arguments[0])
    const canvas = document.createElement("canvas")
    canvas.width = 1600
    canvas.height = 900
    canvas.getContext("2d").fillRect(0, 0, 1600, 900)
    canvas.toBlob((blob) => {
      const transfer = new DataTransfer()
      transfer.items.add(new File([blob], "dropped.png", { type: "image/png" }))
      frame.dispatchEvent(new DragEvent("drop", { bubbles: true, cancelable: true, dataTransfer: transfer }))
    }, "image/png")
  JS

  test "a picture of 16:9 is framed, then saved as a cover of 5:2" do
    log_in_as("maitre")
    visit new_game_table_path
    wait_for_controller("[data-controller~='avatar-cropper']", "avatar-cropper")

    find("#game_table_name").fill_in(with: "La Crypte")
    attach_file "game_table[custom_cover]", file_fixture("wide.jpg"), make_visible: true
    within("dialog[open]") { click_on "Utiliser ce cadrage" }
    assert_selector "#game_table_cover_image_custom:checked", visible: :all
    find("label[for='game_table_sheet_template_id_#{@sheet_template.id}']").click
    click_on "Continuer"

    # « Invitation » is in the band of the steps from the start: wait until it is the current step
    assert_selector "[aria-current=step]", text: "Invitation"
    game_table = GameTable.find_by!(name: "La Crypte")
    assert_predicate game_table, :custom_cover_chosen?
    game_table.custom_cover.blob.open { |file| assert_equal [1600, 640], ImageDimensions.new(file).call }
  end

  test "a picture dropped on the tile that imports is framed like one chosen (shared/_image_upload)" do
    log_in_as("maitre")
    visit new_game_table_path
    wait_for_controller("[data-controller~='image-drop']", "image-drop")

    drop_picture_on("[data-controller~='image-drop']")
    within("dialog[open]") { click_on "Utiliser ce cadrage" }

    assert_selector "#game_table_cover_image_custom:checked", visible: :all
  end

  test "the chosen table of « Mes tables » shows its own picture, not the default cover" do
    game_master = User.find_by!(username: "maitre")
    other_table = GameTableCreator.new(user: game_master, attributes: { name: "La Crypte" },
                                       sheet_template: @sheet_template).call
    own_cover_table = GameTableCreator.new(user: game_master, attributes: { name: "La Tour" },
                                           sheet_template: @sheet_template).call
    own_cover_table.update!(custom_cover: { io: file_fixture("cover.png").open, filename: "cover.png",
                                            content_type: "image/png" })
    log_in_as("maitre")
    visit game_tables_path(table: other_table.id)

    find("a[href*='table=#{own_cover_table.id}']").click

    assert_selector "turbo-frame#chosen_table h1", text: "La Tour"
    assert_stage_shows_its_own_picture
  end

  private

  # Loaded, and the picture of the table. The default cover once put over it (cover_fallback_controller.js, 30 November)
  # depended on when the picture arrived: this Chrome did not show it, the guard stays for the rest
  def assert_stage_shows_its_own_picture
    page.document.synchronize do
      loaded = page.evaluate_script(<<~JS)
        (() => {
          const picture = document.querySelector("turbo-frame#chosen_table img")
          return picture.complete && picture.naturalWidth > 0 && picture.src.includes("active_storage")
        })()
      JS
      raise Capybara::ExpectationNotMet, "the chosen table does not show its own picture" unless loaded
    end
  end

  def log_in_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  # A picture of 16:9 drawn by the page, dropped as a file would be from the desktop
  def drop_picture_on(selector)
    page.execute_script(DROP_A_PICTURE, selector)
  end
end
