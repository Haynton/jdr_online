require "test_helper"

class SheetTemplatesTurnActionsRefresherTest < ActiveSupport::TestCase
  BEFORE = [{ "key" => "action", "label" => "Action" }, { "key" => "bonus_action", "label" => "Action bonus" }].freeze
  NOW = [{ "key" => "action", "label" => "Action" },
         { "key" => "bonus_action", "label" => "Action bonus", "short" => "Bonus" }].freeze

  setup do
    @sheet_template = EquipmentSpellsTemplateBuilder.create_template
    give_the_template(BEFORE)
    @game_table = GameTable.create!(name: "La Crypte", sheet_template: @sheet_template,
                                    template_snapshot: @sheet_template.snapshot)
  end

  test "the new actions of the template are copied into a table made before, nothing else changes" do
    fields_before = @game_table.template_snapshot.dig("character_fields", "fields")
    give_the_template(NOW)

    assert_equal 1, SheetTemplates::TurnActionsRefresher.new.call

    assert_equal NOW, copied_actions
    assert_equal fields_before, @game_table.template_snapshot.dig("character_fields", "fields")
  end

  test "a table already up to date is left alone" do
    assert_equal 0, SheetTemplates::TurnActionsRefresher.new.call
  end

  test "a table whose actions have other keys is left alone: the turns read them by their key" do
    give_the_template([{ "key" => "action", "label" => "Action" }, { "key" => "move", "label" => "Mouvement" }])

    assert_equal 0, SheetTemplates::TurnActionsRefresher.new.call
    assert_equal BEFORE, copied_actions
  end

  private

  def give_the_template(turn_actions)
    @sheet_template.character_fields["turn_actions"] = turn_actions
    @sheet_template.update_columns(character_fields: @sheet_template.character_fields)
  end

  def copied_actions
    @game_table.reload.template_snapshot.dig("character_fields", "turn_actions")
  end
end
