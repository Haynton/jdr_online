# The label of one field of the sheet copied again from its template into the tables made before it changed (decision
# of 1 December: « Inspiration » renamed « Inspiration héroïque », clearer at the table). A table plays with its own
# copy of its template (template_snapshot), never touched otherwise: only this label, for the field of this key, in the
# tables whose template still has it. Returns the number of tables changed
module SheetTemplates
  class FieldLabelRefresher
    def initialize(field_key)
      @field_key = field_key
    end

    def call
      GameTable.where.not(sheet_template_id: nil).includes(:sheet_template).count do |game_table|
        refresh(game_table)
      end
    end

    private

    def refresh(game_table)
      label = template_label(game_table.sheet_template)
      copied_field = copied_fields(game_table).find { |field| field["key"] == @field_key }
      return false if label.blank? || copied_field.nil? || copied_field["label"] == label

      copied_field["label"] = label
      game_table.update_columns(template_snapshot: game_table.template_snapshot)
    end

    def template_label(sheet_template)
      Array(sheet_template.character_fields["fields"]).find { |field| field["key"] == @field_key }&.dig("label")
    end

    def copied_fields(game_table)
      Array(game_table.template_snapshot.dig("character_fields", "fields"))
    end
  end
end
