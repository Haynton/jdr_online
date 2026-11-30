require "test_helper"

class CustomCoversHelperTest < ActionView::TestCase
  test "a table whose picture was taken away shows the default cover, never none" do
    game_table = GameTable.new(name: "Les Marches du Nord")
    game_table.cover_image = GameTable::CUSTOM_COVER

    assert_equal GameTable.cover_image_path(GameTable::DEFAULT_COVER_IMAGE), table_cover(game_table)
  end

  test "a table with a cover of the app shows it" do
    assert_equal "covers/dragon.webp", table_cover(GameTable.new(cover_image: "dragon"))
  end

  test "a table with its own picture shows it by its path" do
    game_table = GameTable.new(name: "Les Marches du Nord")
    game_table.custom_cover.attach(io: file_fixture("cover.png").open, filename: "cover.png", content_type: "image/png")
    game_table.save!

    assert_match %r{\A/rails/active_storage/blobs/proxy/}, table_cover(game_table)
  end
end
