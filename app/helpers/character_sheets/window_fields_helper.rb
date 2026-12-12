# The fields of a sheet drawn in a window (the form of a creature): 32 px, as every control of a window
# (WindowControlsHelper), instead of the 40 px of a page of creation. CharacterSheets::FieldsHelper asks for them
module CharacterSheets
  module WindowFieldsHelper
    WINDOW_TEXTAREA_CLASSES = [
      *(SimpleFormFieldClasses::WINDOW_INPUT.split - TextInput::FIXED_HEIGHT_CLASSES), TextInput::TEXTAREA_CLASSES
    ].join(" ").freeze
    WINDOW_SELECT_CLASSES = "#{SimpleFormFieldClasses::WINDOW_INPUT} #{CollectionSelectInput::SELECT_CLASSES}".freeze

    def with_window_controls
      previous = @window_controls
      @window_controls = true
      yield
    ensure
      @window_controls = previous
    end

    def window_controls?
      @window_controls.present?
    end

    def sheet_input_classes
      window_controls? ? SimpleFormFieldClasses::WINDOW_INPUT : SimpleFormFieldClasses::INPUT
    end

    def sheet_select_classes
      window_controls? ? WINDOW_SELECT_CLASSES : FieldsHelper::SELECT_CLASSES
    end

    def sheet_textarea_classes
      window_controls? ? WINDOW_TEXTAREA_CLASSES : FieldsHelper::TEXTAREA_CLASSES
    end

    def sheet_button_size
      window_controls? ? :window : :compact
    end
  end
end
