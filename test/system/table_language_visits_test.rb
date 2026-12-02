require "application_system_test_case"

# The mark of the pages that play in the language of their table (table_language.js) follows a visit by Turbo, which
# replaces the <body> but not the attributes of <html> (Julien's review of the PR #206: a room entered from « Mes
# tables » missed it, and « Mes tables » left from the room kept it). The window keeps a mark put before the first
# click: every page below is reached by Turbo, never loaded again
class TableLanguageVisitsTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTable.create!(name: "The Northern Marches", status: GameTable::READY_STATUS, locale: "en",
                                    template_snapshot: { "character_fields" => { "fields" => [] } })
    @game_table.participations.create!(user: game_master, role: :game_master)
  end

  test "a room entered from « Mes tables » plays in its language, and « Mes tables » left from it in the app's" do
    log_in_as_the_game_master
    visit game_tables_path(table: @game_table.id)
    execute_script("window.sameVisit = true")

    find("a[href='#{game_table_path(@game_table)}']").click
    assert_selector "html[lang=en]"
    assert_equal({ "X-Table-Language" => "1" }, table_language_headers)

    find("form[action='#{game_tables_path}'] button").click
    find("dialog#confirm-dialog[open] button[value=confirm]").click
    assert_selector "html[lang=fr] #side-nav"
    assert_equal({}, table_language_headers)
    assert evaluate_script("window.sameVisit"), "a page was loaded again instead of being visited by Turbo"
  end

  private

  # The headers table_language.js adds to every request of the page, Turbo or fetch
  def table_language_headers
    evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1]
      import("table_language").then(({ tableLanguageHeaders }) => done(tableLanguageHeaders()))
    JS
  end

  def log_in_as_the_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
