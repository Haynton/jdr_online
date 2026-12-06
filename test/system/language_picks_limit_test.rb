require "application_system_test_case"

# The languages of the Details step: once the two the template allows are ticked, the others are disabled
# (pick_limit_controller.js), until one is unticked
class LanguagePicksLimitTest < ApplicationSystemTestCase
  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    @game_table = GameTable.new(name: "La Guilde", starting_level: 1, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    participation = @game_table.participations.create!(user: player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :draft, creation_step: "details",
                                    sheet: { "class" => "Guerrier", "background" => "Soldat", "level" => 1 })
    visit new_user_session_path
    fill_in "user_email", with: player.email
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  test "the other languages are disabled once two are ticked, and enabled again when one is unticked" do
    visit "/game_tables/#{@game_table.id}/character/steps/details"
    wait_for_controller("fieldset[data-controller~='pick-limit']", "pick-limit")

    find("label", text: "Elfique").click
    find("label", text: "Nain").click

    assert_selector "input[value='Orc'][disabled]", visible: :all
    assert_no_selector "input[value='Elfique'][disabled]", visible: :all

    find("label", text: "Nain").click

    assert_no_selector "input[value='Orc'][disabled]", visible: :all
  end
end
