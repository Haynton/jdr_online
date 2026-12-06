# The answer of one player, or of one creature of the board, to a roll the game master asked (RollRequest): empty while
# it is awaited, then the total, its notation and its dice, written by the server (RollRequests::AnswerRoller). A
# creature's is rolled as soon as it is asked
class RollRequestAnswer < ApplicationRecord
  belongs_to :roll_request
  belongs_to :participation, optional: true
  belongs_to :character, optional: true

  scope :awaited, -> { where(rolled_at: nil) }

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

  def roller_name
    creature? ? character.name : participation.played_name
  end

  def rolled?
    rolled_at.present?
  end

  def awaited?
    !rolled?
  end

  # What the server adds to the die: the modifier of the field on the sheet of the character (FieldTypes#roll_modifier),
  # or what a creature has for it (RollRequests::CreatureModifier), plus the bonus the game master gave
  def modifier
    field = roll_request.field
    return roll_request.bonus unless field
    return roll_request.bonus + RollRequests::CreatureModifier.new(character, field).value if creature?

    roll_request.bonus + FieldTypes.of(field).roll_modifier(field, participation.character.computed_sheet_values)
  end

  # Against the difficulty the game master set: :success or :failure, nil when there is none, or before the roll
  def outcome
    return if roll_request.difficulty.nil? || !rolled?

    total >= roll_request.difficulty ? :success : :failure
  end
end
