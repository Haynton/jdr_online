require "test_helper"

# The tracks of the jukebox (JukeboxTracks): each one with its file, its mood, a free license, its credits, and its
# name in both languages
class JukeboxTracksTest < ActiveSupport::TestCase
  SOUNDS_FOLDER = Rails.root.join("app/assets/sounds")

  test "each track has its file, and each file its track" do
    files = SOUNDS_FOLDER.glob("jukebox/*").map { |path| path.relative_path_from(SOUNDS_FOLDER).to_s }

    assert_equal JukeboxTracks::ALL.map(&:file).sort, files.sort
  end

  test "each key is written in snake_case, once" do
    keys = JukeboxTracks::ALL.map(&:key)

    assert_equal keys.uniq, keys
    keys.each { |key| assert_match SheetTemplates::Check::KEY_FORMAT, key }
  end

  test "each track has a known mood and a free license" do
    JukeboxTracks::ALL.each do |track|
      assert_includes JukeboxTracks::MOODS, track.mood, track.key
      assert_includes JukeboxTracks::LICENSES, track.license, track.key
    end
  end

  test "each mood has at least one track" do
    JukeboxTracks::MOODS.each do |mood|
      assert JukeboxTracks::ALL.any? { |track| track.mood == mood }, "#{mood} has no track"
    end
  end

  test "each track has its credits" do
    JukeboxTracks::ALL.each do |track|
      assert_predicate track.title, :present?, track.key
      assert_predicate track.author, :present?, track.key
      assert track.source_url.start_with?("https://"), track.key
    end
  end

  test "each track and each mood has its name in both languages" do
    names = JukeboxTracks::ALL.map { |track| "jukebox.tracks.#{track.key}" } +
            JukeboxTracks::MOODS.map { |mood| "jukebox.moods.#{mood}" }
    names.product(%i[fr en]).each do |name, locale|
      assert I18n.exists?(name, locale), "#{locale}: #{name}"
    end
  end

  test "a source of the library names its track, nothing that plays names none" do
    assert_equal "epic_boss_battle",
                 JukeboxTracks.from({ "kind" => "library", "key" => "epic_boss_battle" }).key
    assert_nil JukeboxTracks.from(nil)
    assert_nil JukeboxTracks.from({ "kind" => "upload", "id" => 42 })
  end

  test "an unknown key finds nothing" do
    assert_nil JukeboxTracks.find("song_of_the_sirens")
    assert_equal "combat", JukeboxTracks.find("epic_boss_battle").mood
  end
end
