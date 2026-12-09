# The answer of one player, or of one creature of the board, to a roll the game master asked (RollRequest): empty while
# it is awaited, then the total, its notation and its dice, written by the server (RollRequests::AnswerRoller). A
# creature's is rolled as soon as it is asked
class RollRequestAnswer < ApplicationRecord
  belongs_to :roll_request
  belongs_to :participation, optional: true
  belongs_to :character, optional: true

  scope :awaited, -> { where(rolled_at: nil) }

  validates :difficulty, inclusion: { in: RollRequest::DIFFICULTIES }, allow_nil: true

  # The roll a player still has to make: their answer to the open request of their table, nil when nothing waits
  def self.awaited_by(player)
    awaited.joins(:roll_request).merge(RollRequest.open).where(participation: player)
           .includes(roll_request: :game_table).order(:id).last
  end

  def creature?
    character_id.present?
  end

  # Whose sheet the roll reads: the creature, or the character of the player
  def roller
    creature? ? character : participation.character
  end

  # A creature by the number of its token when several share its name (« Guerrier hobgobelin 2 »), as on the board
  def roller_name
    return participation.played_name unless creature?

    character.board_tokens.first&.numbered_name || character.name
  end

  def rolled?
    rolled_at.present?
  end

  def awaited?
    !rolled?
  end

  # What the server adds to the die: the modifier of the field on the sheet of the character (FieldTypes#roll_modifier),
  # or what a creature has for it (RollRequests::CreatureModifier), plus the bonus the game master gave; a d20 less
  # what the levels of its conditions take (exhaustion, Anthony's bug 11 of 6 December)
  def modifier
    modifier_of_the_sheet - d20_penalty
  end

  # Its own difficulty and mode (each concentration save against half of its own damage), else those of the request
  def difficulty
    super || roll_request.difficulty
  end

  def mode_key
    super || roll_request.mode_key
  end

  def own_difficulty?
    self[:difficulty].present?
  end

  def mode
    Array(roll_request.game_table.dice_rolls["modes"]).find { |candidate| candidate["key"] == mode_key } if mode_key
  end

  # Against its difficulty: :success or :failure, nil when there is none, or before the roll
  def outcome
    return if difficulty.nil? || !rolled?

    total >= difficulty ? :success : :failure
  end

  private

  def d20_penalty
    roll_request.sides == 20 ? roller&.d20_penalty_of_conditions.to_i : 0
  end

  def modifier_of_the_sheet
    field = roll_request.field
    return roll_request.bonus unless field
    return roll_request.bonus + RollRequests::CreatureModifier.new(character, field).value if creature?

    roll_request.bonus + FieldTypes.of(field).roll_modifier(field, participation.character.computed_sheet_values)
  end
end
