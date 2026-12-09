# The tracks the game master plays to the table from the room (« Jukebox »), shipped with the application: free music
# only, credited in the legal notice. One track per mood, named by its mood. A new mood: its key in MOODS, its name in
# jukebox.moods (fr.yml and en.yml), its track here and its file in app/assets/sounds/jukebox
module JukeboxTracks
  JukeboxTrack = Data.define(:key, :mood, :title, :author, :license, :source_url) do
    def file
      "jukebox/#{key}.m4a"
    end
  end

  MOODS = %w[combat inn elevator exploration dungeon victory rain].freeze
  LICENSES = %w[CC0 CC-BY-4.0].freeze

  ALL = [
    JukeboxTrack.new(key: "epic_boss_battle", mood: "combat", title: "Epic Boss Battle", author: "Juhani Junkala",
                     license: "CC0", source_url: "https://opengameart.org/content/boss-battle-music"),
    JukeboxTrack.new(key: "medieval_the_old_inn", mood: "inn", title: "The Old Tower Inn", author: "RandomMind",
                     license: "CC0", source_url: "https://opengameart.org/content/medieval-the-old-tower-inn"),
    JukeboxTrack.new(key: "somewhere_in_the_elevator", mood: "elevator", title: "Somewhere in the Elevator",
                     author: "Peachtea", license: "CC0",
                     source_url: "https://opengameart.org/content/somewhere-in-the-elevator"),
    JukeboxTrack.new(key: "medieval_exploration", mood: "exploration", title: "Medieval: Exploration",
                     author: "RandomMind", license: "CC0",
                     source_url: "https://opengameart.org/content/medieval-exploration"),
    JukeboxTrack.new(key: "dark_cavern_ambient", mood: "dungeon", title: "Dark Cavern Ambient",
                     author: "Paul Wortmann", license: "CC0",
                     source_url: "https://opengameart.org/content/dark-cavern-ambient"),
    JukeboxTrack.new(key: "victory_fanfare", mood: "victory", title: "Victory Fanfare (Short)",
                     author: "cynicmusic", license: "CC0",
                     source_url: "https://opengameart.org/content/victory-fanfare-short"),
    JukeboxTrack.new(key: "rain_and_thunder", mood: "rain", title: "Rain and Thunders",
                     author: "kindland", license: "CC0",
                     source_url: "https://opengameart.org/content/rain-and-thunders")
  ].freeze

  # The track of that key, nil for a key the registry does not know
  def self.find(key)
    ALL.find { |track| track.key == key }
  end

  # The track a source of the jukebox names (JukeboxPlayer), nil when nothing plays
  def self.from(source)
    return unless source && source["kind"] == "library"

    find(source["key"])
  end
end
