require "application_system_test_case"

# The window of the settings of a table on « Mes tables » stays a window when the page behind refreshes after a save
# (Anthony's report of 30 November, in Safari: choosing a cover seemed to close it). Safari has no moveBefore: a
# morphing that moves the window takes it out of the page and puts it back, and a <dialog> taken out loses its place
# above the page. The test makes that move itself, in Chrome (which keeps the window through moveBefore)
class TableSettingsDialogTest < ApplicationSystemTestCase
  SAFARI_MOVE_SCRIPT = <<~JS.freeze
    document.addEventListener("turbo:before-render", (event) => {
      const render = event.detail.render
      event.detail.render = async (...args) => {
        await render(...args)
        const dialog = document.querySelector("#table-settings-dialog")
        dialog.parentNode.insertBefore(dialog, dialog.nextSibling)
        window.safariMoveDone = true
      }
    }, { once: true })
  JS

  setup do
    @horror = SheetTemplate.create!(name: "Horreur cosmique", locale: "fr", character_fields: { "fields" => [] })
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr", character_fields: { "fields" => [] })
    @game_table = GameTableCreator.new(user: game_master, attributes: { name: "La Crypte" },
                                       sheet_template: sheet_template).call
  end

  test "a cover chosen in the window keeps it open as a window, even when the refresh moves it" do
    log_in_as("maitre")
    visit game_tables_path(table: @game_table.id)
    find("a[href='#{game_table_table_setting_path(@game_table, 'general')}']").click
    assert_selector "dialog#table-settings-dialog[open]"
    wait_for_controller("#table-settings-dialog", "frame-dialog")

    execute_script(SAFARI_MOVE_SCRIPT)
    find("label[for='game_table_cover_image_dragon']").click

    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "no refresh moved the window" unless evaluate_script("window.safariMoveDone")
    end
    assert_dialog_stays_a_window
  end

  test "a template changed on a draft leaves the window where it was, at the row of the templates" do
    log_in_as("maitre")
    visit game_tables_path(table: @game_table.id)
    find("a[href='#{game_table_table_setting_path(@game_table, 'general')}']").click
    assert_selector "dialog#table-settings-dialog[open]"
    scrolled_to = evaluate_script(<<~JS)
      (() => {
        const section = document.querySelector("#table-settings-dialog section.overflow-y-auto")
        section.scrollTop = section.scrollHeight
        section.dataset.beforeTemplateChange = "true"
        return section.scrollTop
      })()
    JS

    find("label[for='game_table_sheet_template_id_#{@horror.id}']").click

    # The mark put before the change is gone once the window is drawn again, morphed or replaced
    assert_no_selector "#table-settings-dialog section[data-before-template-change]"
    assert_equal @horror, @game_table.reload.sheet_template
    section_scroll = %(document.querySelector("#table-settings-dialog section.overflow-y-auto").scrollTop)
    assert_equal scrolled_to, evaluate_script(section_scroll)
  end

  private

  def assert_dialog_stays_a_window
    page.document.synchronize do
      shown = evaluate_script(%(document.querySelector("#table-settings-dialog").matches(":modal")))
      raise Capybara::ExpectationNotMet, "the window is no longer shown as a window" unless shown
    end
    assert_selector "#table-settings-dialog #game_table_cover_image_dragon:checked", visible: :all
    assert_equal "dragon", @game_table.reload.cover_image
  end

  def log_in_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
