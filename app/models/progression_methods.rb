# The registry of the ways the characters gain their levels (character_fields.progression_methods of a template,
# decision of 29 November, SRD 5.2.1): by experience points the game master gives, or at the milestones of the story
# the game master chooses. One class per way in app/models/progression_methods. Like the other rules of the table, a
# template lists those it offers (type, label and help in the words of the game) and the table picks one (TableRules,
# the first by default). Either way, the game master gives the level (GameTables::LevelGrantsController). A new way:
# its class, its line in ALL
module ProgressionMethods
  ALL = [ProgressionMethods::Experience, ProgressionMethods::Milestones].freeze

  def self.all
    @all ||= ALL.map(&:new)
  end

  def self.keys
    all.map(&:key)
  end

  def self.find(key)
    all.find { |method| method.key == key }
  end
end
