require "test_helper"

class SheetTemplatesFieldLabelRefresherTest < ActiveSupport::TestCase
  setup do
    @sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", sheet_template: @sheet_template,
                                    template_snapshot: @sheet_template.snapshot)
  end

  test "the new label of the field is copied into a table made before, nothing else changes" do
    rename_in_template("level", "Niveau du héros")
    other_fields_before = copied_fields.reject { |field| field["key"] == "level" }

    assert_equal 1, SheetTemplates::FieldLabelRefresher.new("level").call

    assert_equal "Niveau du héros", copied_field("level")["label"]
    assert_equal other_fields_before, copied_fields.reject { |field| field["key"] == "level" }
  end

  test "a table already up to date, or a key the template does not have, is left alone" do
    assert_equal 0, SheetTemplates::FieldLabelRefresher.new("level").call
    assert_equal 0, SheetTemplates::FieldLabelRefresher.new("unknown_key").call
  end

  private

  def rename_in_template(key, label)
    fields = @sheet_template.character_fields["fields"]
    fields.find { |field| field["key"] == key }["label"] = label
    @sheet_template.update_columns(character_fields: @sheet_template.character_fields)
  end

  def copied_fields
    @game_table.reload.template_snapshot.dig("character_fields", "fields")
  end

  def copied_field(key)
    copied_fields.find { |field| field["key"] == key }
  end
end
