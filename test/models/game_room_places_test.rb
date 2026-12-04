require "test_helper"

# Each place of the game room has its name in both languages: the messages of the validator say it, never its key
class GameRoomPlacesTest < ActiveSupport::TestCase
  test "every place is named in French and in English" do
    %i[fr en].each do |locale|
      GameRoomPlaces::ALL.each do |place|
        assert I18n.exists?("sheet_templates.validator.places.#{place}", locale), "#{place} has no name in #{locale}"
      end
    end
  end
end
