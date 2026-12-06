# The lines under the name of the compact character sheet (character_sheets/summary/_compact): the options that shape
# the character and its level, then the lists that describe it
module CharacterSheets
  module CompactIdentityHelper
    # Under the name: the options that shape the character and its level, then the other lists that describe it (its
    # size, its alignment, its languages, its eyes)
    def compact_identity_lines(character)
      level = t("#{CompactSummaryHelper::SCOPE}.level", level: character.current_level) if character.levels_up?
      [[character_card_choices(character).presence, level].compact.join(" · "),
       compact_describing_choices(character).join(" · ")].compact_blank
    end

    private

    def compact_describing_choices(character)
      character.sheet_fields.filter_map do |field|
        type = FieldTypes.of(field)
        value = character.sheet[field["key"]]
        described = value.present? && type.describes_character?(field) && compact_list?(type, field)
        compact_describing_text(type, field, value) if described
      end
    end

    # One option of a plain list after its label (« Yeux : Verts »: « Verts » alone did not say of what); a table
    # (the alignment) or several options (the languages) read on their own
    def compact_describing_text(type, field, value)
      text = type.summary_text(value, field)
      return text if field["grid"] || type.wide_in_summary?

      t("#{CompactSummaryHelper::SCOPE}.labelled_choice", label: field["label"], value: text)
    end

    # A list to pick in (the size, the alignment) or several options (the languages). A text typed (the age, the
    # history) would need its own label
    def compact_list?(type, field)
      type.list_choices(field).present? || type.wide_in_summary?
    end
  end
end
