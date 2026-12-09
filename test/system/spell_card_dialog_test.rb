require "application_system_test_case"

# The big card of a spell at the Spells step (game_tables/character_steps/spells/_card_dialog): its button, in the
# cartouche of the card, puts the spell in the hand and takes it back (spell_card_dialog_controller.js#showToggle)
class SpellCardDialogTest < ApplicationSystemTestCase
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

  test "the button of the big card puts the spell in the hand, then takes it back, its cartouche kept in place of the lower corners of the card" do
    visit "/game_tables/#{@game_table.id}/character/steps/spells"
    wait_for_controller("[data-controller~=spell-card-dialog]", "spell-card-dialog")
    find("[data-action*=spell-card-dialog]", match: :first).click

    within("dialog[open]") do
      toggle = find("[data-spell-card-dialog-target=toggle]", text: /Mettre dans ma main/i)
      assert_selector "[data-spell-card-dialog-target=toggle] svg", count: 4
      assert_selector "[data-spell-card-dialog-target=face] > svg", count: 2
      page.save_screenshot(ENV["SHOT_CARD"]) if ENV["SHOT_CARD"]

      toggle.click
      assert_selector "[data-spell-card-dialog-target=toggle][data-taken]", text: /Retirer de ma main/i
      assert_selector "[data-spell-card-dialog-target=toggle] svg", count: 4
      find("[data-spell-card-dialog-target=toggle]").click
      assert_selector "[data-spell-card-dialog-target=toggle]:not([data-taken])", text: /Mettre dans ma main/i
    end
  end
end
