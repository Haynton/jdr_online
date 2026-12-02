require "application_system_test_case"

# The selector « Langue de la partie » of the first step of the creation of a table (template_language_controller.js):
# the templates of one language at a time, a template of the other language no longer chosen, and the pills of the
# origins of the templates that add up with it
class TemplateLanguageTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @fantasy = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr", character_fields: { "fields" => [] })
    @heroic_fantasy = SheetTemplate.create!(name: "Heroic fantasy", locale: "en", character_fields: { "fields" => [] })
    SheetTemplate.create!(name: "Fantasy maison", locale: "fr", owner: game_master,
                          character_fields: { "fields" => [] })
  end

  test "the templates follow the language chosen, and one of the other language is no longer chosen" do
    open_the_first_step

    assert_selector "label", text: "Fantasy héroïque"
    assert_no_selector "label", text: "Heroic fantasy"
    find("label[for='game_table_sheet_template_id_#{@fantasy.id}']").click
    assert_selector "#game_table_sheet_template_id_#{@fantasy.id}:checked", visible: :all

    choose_language("English")

    assert_selector "label", text: "Heroic fantasy"
    assert_no_selector "label", text: "Fantasy héroïque"
    assert_no_selector "input[name='game_table[sheet_template_id]']:checked", visible: :all
  end

  test "a table made from a template of the other language plays in that language" do
    open_the_first_step
    find("#game_table_name").fill_in(with: "The Northern Marches")

    choose_language("English")
    find("label[for='game_table_sheet_template_id_#{@heroic_fantasy.id}']").click
    click_on "Continuer"

    assert_selector "[aria-current=step]", text: "Invitation"
    assert_equal "en", GameTable.find_by!(name: "The Northern Marches").locale
  end

  test "with the pill of the templates of the game master, a language without any says so" do
    open_the_first_step
    click_on "Mes modèles"
    assert_selector "label", text: "Fantasy maison"

    choose_language("English")

    assert_no_selector "label", text: "Fantasy maison"
    assert_text "Aucun modèle de ce côté pour l'instant."
  end

  private

  def open_the_first_step
    log_in_as_the_game_master
    visit new_game_table_path
    wait_for_controller("[data-controller~='template-language']", "template-language")
  end

  def log_in_as_the_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  def choose_language(name)
    find("[role=radiogroup] label", text: name).click
  end
end
