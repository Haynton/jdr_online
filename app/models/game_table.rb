class GameTable < ApplicationRecord
  include SheetTemplateChoice
  include TemplateCopy
  include TableRules
  include TableProgression
  include TableCreationFinish
  include TableBroadcasts
  include CustomCover

  # 41 characters at most, « Les ballades du troubadour du contrefais. » (decision of 29 November: the name in large
  # on its cover holds on two lines). The column in the database allows 60: the older tables keep their name
  NAME_MAX_LENGTH = 41
  # The images of app/assets/images/covers (WebP, 1600 px wide), each with its theme, which filters them when a game
  # master picks one. The order is the one of the row. The default one is also the default of the column.
  # A new cover: its file, its line here, its label in game_tables.covers (fr.yml and en.yml)
  COVER_THEMES = {
    "sentinelle" => "fantasy", "citadelle" => "fantasy", "dragon" => "fantasy", "gobelins" => "fantasy",
    "village" => "fantasy", "hobbit" => "fantasy", "wolf" => "fantasy",
    "lovecraft" => "horror",
    "cyberpunk" => "science_fiction", "metropole" => "science_fiction"
  }.freeze
  COVER_IMAGES = COVER_THEMES.keys.freeze
  # In the order of their pills
  COVER_THEME_NAMES = COVER_THEMES.values.uniq.freeze
  DEFAULT_COVER_IMAGE = "sentinelle".freeze
  # Default of the status column: the table is not fully set up yet. Any other status counts as in progress
  # (decision: the exact list of statuses comes with the creation form)
  DRAFT_STATUS = "draft".freeze
  # Set by the last step of the creation: players may join the table through its invitation link
  READY_STATUS = "ready".freeze
  # The steps of the creation, in order: creation_step holds the number of the step reached (1 for "details").
  # Three steps since the decision of 29 November (feature/p1-table-creation-three-steps): what the table is (details),
  # its invitation (summary, the key kept: its pages and texts are named so), then « Préparer ma campagne »
  # (preparation), optional, which finishes the creation. Its rules are set in the window of its settings
  CREATION_STEPS = %w[details summary preparation].freeze
  # A step that comes with its milestone: shown as coming soon until then, and skipped by the creation. None for now
  # (the maps are a step since feature/p1-table-maps-step)
  LATER_CREATION_STEPS = [].freeze
  AVAILABLE_CREATION_STEPS = (CREATION_STEPS - LATER_CREATION_STEPS).freeze
  # The level of the characters when the game begins, chosen by the game master. Same bounds as in the database
  STARTING_LEVELS = (1..20)

  # The secret part of the invitation link, given to each new table. Regenerating it disables the old link
  has_secure_token :invite_token
  include VideoCallOfTable

  # The template the table was made from, for information only: the table plays with template_snapshot
  belongs_to :sheet_template, optional: true
  has_many :participations, dependent: :destroy
  has_many :users, through: :participations
  has_many :characters, dependent: :destroy
  # The NPCs and monsters of the game master, in the order they were added
  has_many :npcs, -> { of_game_master.order(:id) }, class_name: "Character", inverse_of: :game_table
  # Its own catalog entries: copies of entries of its template changed for it, entries added (Catalogs::TableCatalog)
  has_many :catalog_entries, dependent: :destroy
  has_many :chat_messages, dependent: :delete_all
  # The rolls the game master asked from the game room (RollRequests::Sender)
  has_many :roll_requests, dependent: :destroy
  # Its maps, in the order they were added (step Maps)
  has_many :game_maps, -> { order(:id) }, dependent: :destroy, inverse_of: :game_table
  # The map on the board of the game room, put there by the game master and seen by everyone at the table. Emptied by
  # the database when that map is deleted
  belongs_to :board_game_map, class_name: "GameMap", optional: true
  has_one :turn_by_turn, dependent: :destroy

  # What the list of its participants reads (avatar, username, the character the question « Retirer ? » names)
  scope :with_participants, -> { includes(participations: [:character, { user: { avatar_attachment: :blob } }]) }

  # Typed in a text area of one line on the first step of the creation: a line break or spaces around are taken away
  normalizes :name, with: lambda(&:squish)
  validates :name, presence: true, length: { maximum: NAME_MAX_LENGTH }
  validate :board_game_map_is_a_drawn_map_of_the_table
  validates :cover_image, inclusion: { in: COVER_IMAGES + [CUSTOM_COVER] }
  validates :starting_level, inclusion: { in: STARTING_LEVELS }

  # A turn by turn under way: the players then keep their spells (decision of Anthony, 6 December)
  def turns_running?
    turn_by_turn&.running? || false
  end

  # The template makes its characters start at a level the table sets (a field from_table: "starting_level"): the
  # step Settings then asks it. A template without levels ("Cosmic horror") asks nothing there
  def asks_starting_level?
    character_sheet_fields.any? { |field| field["from_table"] == "starting_level" }
  end

  # Some option of the template offers skills to pick (skill_choices: the class): the step Settings then asks whether
  # they are limited to what it offers (limit_skill_choices)
  def asks_skill_choices?
    CharacterSheets::SkillChoices.new(fields: character_sheet_fields, sheet: {}).skill_keys.any?
  end

  # The fields asked when a player makes their character: all but the states of the game (at_creation: false,
  # decision: the inspiration or the temporary hit points only change during the game) and the values given by the
  # table (from_table: the level, set by the game master)
  def character_creation_fields
    character_sheet_fields.reject { |field| field["at_creation"] == false || field["from_table"] }
  end

  # What a new character starts with, given by the table: the level of the field marked from_table
  def character_values_from_table
    character_sheet_fields.select { |field| field["from_table"] == "starting_level" }
                          .to_h { |field| [field["key"], starting_level] }
  end

  # The abilities of the character sheet (fields of the ability type), the ones the dice can roll
  def ability_fields
    character_sheet_fields.select { |field| field["type"] == "ability" }
  end

  # Players join through the invitation link once the creation is over
  # A cover of the app, by its key. The cover of a table, which may be its own picture: GameTablesHelper#table_cover
  def self.cover_image_path(cover_image)
    "covers/#{cover_image}.webp"
  end

  def draft?
    status == DRAFT_STATUS
  end

  # The step that comes after this one, skipping the steps of a later milestone
  def self.next_creation_step(step)
    AVAILABLE_CREATION_STEPS[AVAILABLE_CREATION_STEPS.index(step) + 1]
  end

  # Where "Resume the creation" leads: the step reached, or the last one before it that exists already
  def resume_creation_step
    reached_steps = CREATION_STEPS.first(creation_step.to_i.clamp(1, CREATION_STEPS.size))
    (reached_steps & AVAILABLE_CREATION_STEPS).last
  end

  # Never goes back: taking up an earlier step again keeps the progress made
  def reach_creation_step(step)
    step_number = CREATION_STEPS.index(step) + 1
    update!(creation_step: step_number) if step_number > creation_step.to_i
  end

  # Read in Ruby: "My tables" loads the participations of every table at once, without a query per card.
  # Only the players who accepted: a pending invitation does not count yet
  def players
    player_participations.select(&:accepted?).map(&:user)
  end

  def players_count
    player_participations.count(&:accepted?)
  end

  # Read in Ruby, like the players: who sent the invitations of the table
  def game_master
    participations.detect(&:game_master?)&.user
  end

  # Every invited player, pending or accepted, in the order they were invited (summary of the creation)
  def player_participations
    participations.select(&:player?).sort_by(&:created_at)
  end

  # The map of the board as a page shows it: the game master always sees it; the players do not while it is hidden from
  # them (a new map drawn in the map editor of the room, until « Terminer »: they keep the message of an empty board)
  def board_map_seen_by(game_master:)
    board_game_map if game_master || board_map_shown?
  end

  # The turn by turn read again from the database at its next use: this copy of the table may hold it as it was
  # before another copy moved it on or ended it (TurnByTurns::NextTurn#pass_over, TurnByTurns::Ending)
  def forget_the_turn_by_turn = association(:turn_by_turn).reset

  private

  # Only one of its own maps, drawn in the editor (or played on its picture): a map sent as an image alone, before the
  # editor, has no grid to play on. The id of a map of another table is refused, never only hidden in the page
  def board_game_map_is_a_drawn_map_of_the_table
    return unless board_game_map

    errors.add(:board_game_map, :not_on_table) unless board_game_map.game_table_id == id
    errors.add(:board_game_map, :not_drawn) unless board_game_map.drawn?
  end
end
