require "test_helper"

class ImageDimensionsTest < ActiveSupport::TestCase
  def dimensions_of(path)
    File.open(path, "rb") { |file| ImageDimensions.new(file).call }
  end

  def fixture_path(name)
    file_fixture(name).to_s
  end

  test "reads the size of a PNG" do
    assert_equal [100, 40], dimensions_of(fixture_path("cover.png"))
  end

  test "reads the size of a JPEG, after its metadata" do
    assert_equal [100, 40], dimensions_of(fixture_path("cover.jpg"))
    assert_equal [160, 90], dimensions_of(fixture_path("wide.jpg"))
  end

  test "reads the size of a lossy WebP and of a lossless one" do
    assert_equal [1600, 640], dimensions_of(Rails.root.join("app/assets/images/covers/sentinelle.webp").to_s)
    assert_equal [100, 40], dimensions_of(fixture_path("cover_lossless.webp"))
  end

  test "reads the size of an extended WebP" do
    header = "RIFF#{[22].pack('V')}WEBPVP8X#{[10].pack('V')}\0\0\0\0#{[1599].pack('V')[0, 3]}#{[639].pack('V')[0, 3]}"

    assert_equal [1600, 640], ImageDimensions.new(StringIO.new(header.b)).call
  end

  test "gives nothing for a file that is not a picture, or a cut header" do
    assert_nil dimensions_of(fixture_path("notes.txt"))
    assert_nil ImageDimensions.new(StringIO.new("\x89PNG\r\n\x1A\n".b)).call
    assert_nil ImageDimensions.new(StringIO.new("\xFF\xD8\xFF\xE0".b)).call
  end

  test "puts the file back at its start, for Active Storage to send it" do
    File.open(fixture_path("cover.jpg"), "rb") do |file|
      ImageDimensions.new(file).call

      assert_equal 0, file.pos
    end
  end
end
