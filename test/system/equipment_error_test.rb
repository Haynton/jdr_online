require "application_system_test_case"

# The error of a block of the starting equipment: said in a floating message that stays, the block red, which goes
# away as soon as what it asks is done (clear_error_controller.js)
class EquipmentErrorTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD)
    player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    participation = @game_table.participations.create!(user: player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :draft, creation_step: "equipment",
                                    sheet: { "class" => "Mage" })
    visit new_user_session_path
    fill_in "user_email", with: player.email
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  test "the item of your choice still to pick is said on Continue, then the message goes once it is picked" do
    visit "/game_tables/#{@game_table.id}/character/steps/equipment"
    find("button[type=submit], input[type=submit]", match: :first).click

    assert_selector "[data-controller=toast] li", text: /un objet au choix reste à choisir/
    assert_selector "fieldset[aria-invalid=true] legend"
    select "Luth", from: find("select[name$='[picks][a][1]']")[:id]

    assert_no_selector "fieldset[aria-invalid=true]"
    assert_no_selector "[data-controller=toast]"
    assert_selector "p[data-clear-error-target=message][hidden]", visible: :hidden
  end
end
