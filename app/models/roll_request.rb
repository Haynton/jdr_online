# A roll the game master asks from the game room, to the whole table or to some players (RollRequests::Sender): a field
# of the sheet the template offers (a skill, a saving throw, an ability: RollRequestChoices), rolled on the die of the
# checks of the template, or free dice; a bonus added, a mode (advantage), a difficulty kept by the game master, and
# who reads the results. One answer per player asked, filled when the server rolls (RollRequests::AnswerRoller).
# purpose: why the server asked it itself, nil for a roll of the game master; « concentration », the saving throw of a
# character hurt while concentrating (RollRequests::ConcentrationSave), whose failure ends it.
# damage: what the roll decides against a difficulty (a dragon's breath, « 16d6 feu »), dealt by
# RollRequests::SaveDamage once everyone asked has rolled: all of it on a failure, half on a success if half_on_success.
# origin_character: the fighter whose turn caused it (the dragon of the breath), told to who rolls (RollRequests::Origin)
class RollRequest < ApplicationRecord
  # Who reads a result in the feed: the whole table, the player who rolled and the game master, the game master alone
  # (the player rolls without seeing it: a trap they must not guess)
  RESULT_SEEN_BY = %w[table roller game_master].freeze
  DIFFICULTIES = 1..40
  CONCENTRATION = "concentration".freeze
  PURPOSES = [CONCENTRATION].freeze

  belongs_to :game_table
  belongs_to :origin_character, class_name: "Character", optional: true
  has_many :answers, -> { order(:id) }, class_name: "RollRequestAnswer", dependent: :delete_all,
                                        inverse_of: :roll_request

  validates :sides, inclusion: { in: DiceRolls::Roller::SIDES }
  validates :count, inclusion: { in: DiceRolls::Roller::COUNTS }
  validates :bonus, inclusion: { in: DiceRolls::Roller::BONUSES }
  validates :difficulty, inclusion: { in: DIFFICULTIES }, allow_nil: true
  validates :result_seen_by, inclusion: { in: RESULT_SEEN_BY }
  validates :purpose, inclusion: { in: PURPOSES }, allow_nil: true
  validate :field_offered, if: :field_key
  validates :damage, length: { maximum: 100 }, allow_nil: true
  validate :damage_rolled, if: :damage

  scope :open, -> { where(closed_at: nil) }

  # « Jet secret »: the server rolls for everyone at once, the results for the game master alone
  def secret?
    result_seen_by == "game_master"
  end

  # The field of the sheet asked, nil for free dice
  def field
    RollRequestChoices.new(game_table).field(field_key) if field_key
  end

  def label
    field&.fetch("label")
  end

  def free_dice?
    field_key.nil?
  end

  def concentration?
    purpose == CONCENTRATION
  end

  def closed?
    closed_at.present?
  end

  def mode
    Array(game_table.dice_rolls["modes"]).find { |candidate| candidate["key"] == mode_key } if mode_key
  end

  # The difficulty and the mode of each player who rolls against their own (RollRequests::Sender, own)
  def own_rolls
    answers.select { |answer| answer.participation_id && answer.own_difficulty? }
           .to_h { |answer| [answer.participation_id, answer.slice(:difficulty, :mode_key).compact] }
  end

  def deals_damage?
    damage.present?
  end

  private

  # Its dice rolled by the server, against a difficulty that says who fails
  def damage_rolled
    errors.add(:damage, :invalid) if CreatureDamage.parts(damage).empty?
    errors.add(:difficulty, :blank) if difficulty.nil?
  end

  def field_offered
    errors.add(:field_key, :inclusion) unless field
  end
end
