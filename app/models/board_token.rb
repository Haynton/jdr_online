class BoardToken < ApplicationRecord
  include TokenFighter

  belongs_to :game_map
  belongs_to :character

  validates :hidden, inclusion: { in: [true, false] }
  validates :column, :row, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :initiative, numericality: { only_integer: true }, allow_nil: true
  validates :turn_position, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :cell_inside_the_grid
  validate :cell_free
  validate :cell_not_blocked, on: :create
  validate :character_of_the_table

  before_create :take_placement, unless: -> { character.pc? }
  # One creature, one sheet (docs/fiches-creatures.md): a character has one token a map, its hit points and its
  # conditions on its own sheet, which follows it from a map to another
  before_create :keep_one_token_of_a_character
  before_save :take_number_when_first_shown, unless: -> { character.pc? }

  def self.hidden_at_first?(character)
    !character.pc?
  end

  # For the game master: A, B, C among the creatures of its name on the map, none for the only one of its name
  # (GameMap#letters_shown_for?) nor for a player's token
  def letter
    return unless placement.positive? && game_map.letters_shown_for?(character.name)

    remaining = placement
    letters = +""
    while remaining.positive?
      remaining, remainder = (remaining - 1).divmod(26)
      letters.prepend(("A".ord + remainder).chr)
    end
    letters
  end

  def save_on_its_cell
    transaction(requires_new: true) { save }
  rescue ActiveRecord::RecordNotUnique
    errors.add(:base, :cell_taken)
    false
  end

  # The first of a name shows none (« Gobelin », then « Gobelin 2 »)
  def shown_number
    number unless number.nil? || number == 1
  end

  # One creature, one sheet (docs/fiches-creatures.md): its name is its creature's, renamed in its window
  def displayed_name
    character.name
  end

  # With the number of its portrait when several share the name (« Gobelin 2 »): which one an attack aims at
  def numbered_name
    [displayed_name, shown_number].compact.join(" ")
  end

  # The game master moves any token; a player the token of their own character, and those of its companions
  def movable_by?(participation)
    return true if participation.game_master?

    own_character = participation.character
    return false unless own_character&.complete?

    character_id == own_character.id || (character.companion? && character.owner_character_id == own_character.id)
  end

  private

  def take_placement
    self.placement = game_map.take_token_placement(character.name)
  end

  def keep_one_token_of_a_character
    game_map.lock!
    return unless game_map.board_tokens.exists?(character:)

    errors.add(:character, :already_on_the_map)
    throw :abort
  end

  def take_number_when_first_shown
    return if hidden? || number

    self.number = game_map.take_token_number(character.name)
  end

  def cell_not_blocked
    return unless game_map&.drawn? && column && row

    errors.add(:base, :cell_blocked) if game_map.passage.blocked_cells.include?([column, row])
  end

  def cell_free
    return unless game_map

    errors.add(:base, :cell_taken) if game_map.board_tokens.where(column:, row:).where.not(id:).exists?
  end

  def cell_inside_the_grid
    return unless game_map && column && row
    return if column < game_map.columns.to_i && row < game_map.rows.to_i

    errors.add(:base, :outside_grid)
  end

  def character_of_the_table
    return unless game_map && character
    return if character.game_table_id == game_map.game_table_id && character.placeable_on_the_board?

    errors.add(:character, :not_a_character_of_the_table)
  end
end
