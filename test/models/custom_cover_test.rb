require "test_helper"

class CustomCoverTest < ActiveSupport::TestCase
  def table_with_cover(file_name, content_type)
    game_table = GameTable.new(name: "Les Marches du Nord")
    game_table.custom_cover.attach(io: file_fixture(file_name).open, filename: file_name, content_type: content_type)
    game_table
  end

  test "a picture of the shape of the covers becomes the cover of the table" do
    game_table = table_with_cover("cover.jpg", "image/jpeg")

    assert game_table.save
    assert_predicate game_table, :custom_cover_chosen?
    assert_equal GameTable::CUSTOM_COVER, game_table.reload.cover_image
  end

  test "a picture of another shape is refused" do
    game_table = table_with_cover("wide.jpg", "image/jpeg")

    assert game_table.tap(&:validate).errors.of_kind?(:custom_cover, :wrong_shape)
  end

  test "a file that is not a picture is refused" do
    game_table = table_with_cover("notes.txt", "text/plain")

    assert game_table.tap(&:validate).errors.of_kind?(:custom_cover, :content_type)
  end

  test "a picture with an image type but no readable size is refused" do
    game_table = GameTable.new(name: "Les Marches du Nord")
    game_table.custom_cover.attach(io: StringIO.new("not a picture"), filename: "cover.png", content_type: "image/png")

    assert game_table.tap(&:validate).errors.of_kind?(:custom_cover, :wrong_shape)
  end

  test "the custom cover cannot be chosen without its picture" do
    game_table = GameTable.new(name: "Les Marches du Nord", cover_image: GameTable::CUSTOM_COVER)

    assert game_table.tap(&:validate).errors.of_kind?(:cover_image, :inclusion)
  end

  test "a cover of the app chosen afterwards keeps the picture, to be chosen again" do
    game_table = table_with_cover("cover.png", "image/png")
    game_table.save!

    game_table.update!(cover_image: "dragon")
    assert_predicate game_table.custom_cover, :attached?
    assert game_table.update(cover_image: GameTable::CUSTOM_COVER)
  end

  test "taken away, the picture leaves and the table comes back to the default cover" do
    game_table = table_with_cover("cover.png", "image/png")
    game_table.save!

    game_table.update!(remove_custom_cover: true, cover_image: "dragon")

    assert_not_predicate game_table.reload.custom_cover, :attached?
    assert_equal "dragon", game_table.cover_image
  end

  test "taken away while it is the cover, the table gets the default cover, never none" do
    game_table = table_with_cover("cover.png", "image/png")
    game_table.save!

    game_table.update!(remove_custom_cover: true)

    assert_equal GameTable::DEFAULT_COVER_IMAGE, game_table.reload.cover_image
  end
end
