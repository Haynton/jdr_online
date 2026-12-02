module FieldTypes
  # A text: one line when it is short (short: true), a text area otherwise. A long text marked in_summary is shown
  # on the compact summary of the creation and in the panel « Détails » of the game room, where the long texts are
  # left out otherwise (the notes of « Plateau libre », which are the whole sheet)
  class Text < Base
    KEY = "text".freeze
    OWN_PARAMETERS = %w[short in_summary].freeze
    MAX_LENGTH = 2000

    def flow_group(field)
      field["short"] ? :lists : :texts
    end

    def summary_group(field)
      field["short"] ? :facts : :texts
    end

    def describes_character?(_field)
      true
    end

    def error_for(value, _field, **)
      return [:invalid] unless value.is_a?(String)

      [:too_long, { count: MAX_LENGTH }] if value.length > MAX_LENGTH
    end
  end
end
