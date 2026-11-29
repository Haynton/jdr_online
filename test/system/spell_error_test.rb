require "application_system_test_case"

# The floating error of the Spells step (spells still to pick): it stays after Continue, and goes as soon as every part
# holds its spells (spell_hand_controller.js#allPicked), without a second Continue
class SpellErrorTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD)
    player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    participation = @game_table.participations.create!(user: player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :draft, creation_step: "spells",
                                    sheet: { "class" => "Mage", "class_equipment" => { "option" => "b" } })
    visit new_user_session_path
    fill_in "user_email", with: player.email
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  test "the spells still to pick are said on Continue, then the message goes once they are picked" do
    visit "/game_tables/#{@game_table.id}/character/steps/spells"
    find("button[type=submit], input[type=submit]", match: :first).click
    assert_selector "[data-controller=toast] p", text: /Il manque 2 sorts dans/

    %w[fire-bolt light].each { |key| find("label[for$='_#{key.underscore}']").click }
    find("button[data-spell-hand-target=partButton]", text: /Sorts préparés/).click
    %w[magic-missile shield].each { |key| find("label[for$='_#{key.underscore}']").click }

    assert_no_selector "[data-controller=toast]"
  end
end
