# A map of a table (step Maps of its creation). Either a copy of a map of « Mes cartes » (map_template, emptied if
# that one is deleted: the table keeps its copy), with the size of its grid and its drawing (layout, checked by
# MapLayoutValidator like a map of « Mes cartes »), played on a drawing or on its picture; or, sent before the editor
# existed, an image and the size of its cells in pixels of the image, shown or not. An image is a picture of the
# formats a browser shows (PNG, JPEG, WebP), 10 MB at most: stored on the disk in development, by Cloudinary in
# production
class GameMap < ApplicationRecord
  # Same limit as the name column in the database
  NAME_MAX_LENGTH = 60
  # Same bounds as in the database: a cell of 10 px is hardly seen, one of 500 px holds a whole room
  GRID_CELL_SIZES = (10..500)
  IMAGE_CONTENT_TYPES = %w[image/png image/jpeg image/webp].freeze
  IMAGE_MAX_SIZE = 10.megabytes

  include PlayedOnPicture
  include ChangedInPlay
  include DeletedFromTheBoard

  belongs_to :game_table
  belongs_to :map_template, optional: true
  has_many :board_tokens, -> { order(:id) }, dependent: :delete_all, inverse_of: :game_map
  has_one_attached :image

  validates :name, presence: true, length: { maximum: NAME_MAX_LENGTH }
  validates :grid_cell_size, numericality: { only_integer: true, in: GRID_CELL_SIZES }
  # The bounds given to the message, like a map of « Mes cartes »
  validates :columns, :rows, numericality: { only_integer: true, in: MapTemplate::GRID_SIZES,
                                             minimum: MapTemplate::GRID_SIZES.min,
                                             maximum: MapTemplate::GRID_SIZES.max }, if: :drawn?
  # An event its game no longer declares (a trap renamed or removed from the template) would refuse every save of the
  # map: it goes, like the tokens of a character deleted
  before_validation :drop_events_the_game_no_longer_declares, if: :drawn?
  validates_with MapLayoutValidator, if: :drawn?
  validate :image_is_a_picture

  after_update_commit :drop_board_tokens_outside_the_grid, if: -> { saved_change_to_columns? || saved_change_to_rows? }

  # A copy of a map of « Mes cartes », drawn in the editor (or played on its picture), rather than an image alone
  def drawn?
    !layout.nil?
  end

  # The map editor reads and sends the picture of a map under this name (MapTemplate#picture): here, its image
  def picture
    image
  end

  def picture=(file)
    self.image = file
  end

  # Changes with what draws the whole board again: another map, size, way of making it or picture
  def board_key
    [id, columns, rows, layout&.dig("mode"), image.attachment&.blob_id].join("-")
  end

  # Played on its picture: the drawing says so (MapTemplate, mode "picture")
  def on_picture?
    drawn? && layout["mode"] == "picture"
  end

  # For the board: the cells no token stands on, the sides no token crosses (MapPassage), and the cells of the creatures
  # a token walks around (CreaturesInTheWay). Nothing on a map sent as an image before the editor
  def passage(creature_cells: [])
    MapPassage.new(self, creature_cells:) if drawn?
  end

  # For the board: the tokens put in the editor, where the game begins (Anthony's decision: the board starts from
  # them). [{ character:, column:, row:, hidden: }], in the order they were put; hidden from the players unless the game
  # master shows it
  def placed_tokens
    tokens = layout.to_h.fetch("tokens", [])
    characters = game_table.characters.placeable_on_the_board.where(id: tokens.pluck("character_id")).index_by(&:id)
    tokens.map do |token|
      character = characters.fetch(token["character_id"])
      { character:, column: token["column"], row: token["row"],
        hidden: token.fetch("hidden") { BoardToken.hidden_at_first?(character) } }
    end
  end

  def tokens_copied?
    tokens_copied_at.present?
  end

  # The letters of the game master (A, B, C) and the numbers of the players (« Gobelin 2 ») are counted by the name of
  # the creature (decisions of Anthony, 5 December), now that a band of goblins is a goblin each
  # (docs/fiches-creatures.md): token_counters["Gobelin"] = { "placed" => 3, "revealed" => 2 }. Never given twice
  def take_token_placement(creature_name)
    take_next(creature_name, "placed")
  end

  def take_token_number(creature_name)
    take_next(creature_name, "revealed")
  end

  # A letter tells apart the creatures of one name: none while a creature is the only one of its name put on the map.
  # Once two were, the letters stay, even if one goes (a letter never changes during a fight)
  def letters_shown_for?(creature_name)
    token_counters.dig(creature_name, "placed").to_i > 1
  end

  # Each list of its tokens read for a page takes the next number, in the order they are read: a page drops a list
  # older than the one it shows (a message arrived late, behind a newer one)
  def numbered_tokens(tokens)
    GameMap.transaction do
      GameMap.where(id:).update_all("tokens_version = tokens_version + 1")
      [GameMap.where(id:).pick(:tokens_version), tokens.to_a]
    end
  end

  # A character of the table deleted: its tokens leave the maps (unchecked: only a list is shortened)
  def take_away_tokens_of(character)
    tokens = layout.to_h.fetch("tokens", [])
    kept_tokens = tokens.reject { |token| token["character_id"] == character.id }
    update_columns(layout: layout.merge("tokens" => kept_tokens)) if kept_tokens.size < tokens.size
  end

  private

  def take_next(creature_name, counter)
    with_lock do
      counters = token_counters.fetch(creature_name, {})
      next_value = counters[counter].to_i + 1
      update_columns(token_counters: token_counters.merge(creature_name => counters.merge(counter => next_value)))
      next_value
    end
  end

  def drop_events_the_game_no_longer_declares
    events = layout.is_a?(Hash) ? layout["events"] : nil
    return unless events.is_a?(Array) && events.all?(Hash) && game_table

    declared = game_table.map_events.pluck("key")
    kept = events.select { |event| declared.include?(event["key"]) }
    return if kept.size == events.size

    self.layout = kept.empty? ? layout.except("events") : layout.merge("events" => kept)
  end

  def drop_board_tokens_outside_the_grid
    BoardTokensOutsideTheGrid.new(self).call
  end

  # Required for an image alone. A copy needs none: a map of « Mes cartes » may be played on a picture not sent yet
  def image_is_a_picture
    return errors.add(:image, :blank) if !image.attached? && !drawn?
    return unless image.attached?

    errors.add(:image, :content_type) unless IMAGE_CONTENT_TYPES.include?(image.blob.content_type)
    errors.add(:image, :too_big, count: IMAGE_MAX_SIZE / 1.megabyte) if image.blob.byte_size > IMAGE_MAX_SIZE
  end
end
