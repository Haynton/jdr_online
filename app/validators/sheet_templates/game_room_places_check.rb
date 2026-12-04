module SheetTemplates
  # Where the fields of each part show in the game room (their setting game_room, GameRoomPlaces): places the room
  # knows, and a single field in the gold box (GameRoomPlaces::SINGLE)
  class GameRoomPlacesCheck < Check
    def call
      PARTS.flat_map do |part|
        fields = fields_of(part)
        single_place_errors(part, fields) + fields.flat_map { |field| unknown_place_errors(part, field) }
      end
    end

    private

    def single_place_errors(part, fields)
      GameRoomPlaces::SINGLE.filter_map do |place|
        next if GameRoomPlaces.fields(fields, place).size <= 1

        [:several_fields_in_place, context(part).merge(place: I18n.t("sheet_templates.validator.places.#{place}"))]
      end
    end

    def unknown_place_errors(part, field)
      places = field["game_room"]
      return [] unless places.is_a?(Array)

      (places - GameRoomPlaces::ALL).map do |place|
        [:unknown_parameter_value, context(part, field).merge(parameter: "game_room", value: place.to_s)]
      end
    end
  end
end
