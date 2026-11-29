require "test_helper"

# The floating errors of the creation: a message already a sentence alone, one that needs its attribute with it
module CharacterSheets
  class CreationFrameHelperTest < ActionView::TestCase
    include CharacterSheets::CreationFrameHelper

    test "a message already a sentence is not preceded by its attribute, in either language" do
      %i[fr en].each do |locale|
        I18n.with_locale(locale) do
          error = ActiveModel::Error.new(Character.new, :spells, :too_few_spells, group: "Cantrips", count: 1)
          assert_equal error.message, character_error_message(error, {}, [])
        end
      end
    end

    test "a message that starts with a small letter keeps its attribute before it" do
      I18n.with_locale(:fr) do
        error = ActiveModel::Error.new(Character.new, :name, :blank)
        assert_equal "Nom du personnage doit être rempli(e)", character_error_message(error, {}, [])
      end
    end
  end
end
