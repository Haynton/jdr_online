require "test_helper"

# The expertise on the step of the skills: the page knows how many the class gives (2 for a rogue at level 1), so that
# skill_rows_controller.js disables the other boxes « Expertise » once they are all picked
class ExpertiseStepTest < ActionDispatch::IntegrationTest
  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    @game_table = GameTable.new(name: "La Guilde", starting_level: 1, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    participation = @game_table.participations.create!(user: @player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :draft, creation_step: "skills",
                                    sheet: { "class" => "Roublard", "background" => "Criminel", "level" => 1 })
  end

  test "the step of the skills gives the number of expertise the class allows" do
    sign_in @player
    get game_table_character_step_path(@game_table, "skills")

    assert_select "[data-controller~=skill-rows][data-skill-rows-expertise-allowed-value='2']"
  end
end
