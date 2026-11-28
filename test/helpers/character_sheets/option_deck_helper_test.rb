require "test_helper"

# The tall cards of a deck in rows as even as can be, six at most: the classes in two rows of six, the species in five
# and four, the backgrounds in one row
module CharacterSheets
  class OptionDeckHelperTest < ActionView::TestCase
    include CharacterSheets::OptionDeckHelper

    test "the options go in even rows of six at most" do
      assert_equal [6, 6], option_deck_rows((1..12).to_a).map(&:size)
      assert_equal [5, 4], option_deck_rows((1..9).to_a).map(&:size)
      assert_equal [4], option_deck_rows((1..4).to_a).map(&:size)
      assert_equal [4, 3], option_deck_rows((1..7).to_a).map(&:size)
      assert_empty option_deck_rows([])
    end

    test "every icon a card may name has its drawing" do
      OptionIcons::PARTIALS.each_value do |partial|
        file = Rails.root.join("app/views", File.dirname(partial), "_#{File.basename(partial)}.html.erb")
        assert_predicate file, :exist?, partial
      end
    end
  end
end
