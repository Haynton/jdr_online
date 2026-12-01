# A map of a table deleted while it is on the board: every page gets the empty board. A turn by turn played on it ends
# first, before its tokens go (like another map put on the board, BoardMapChanger): the strips leave the fight and
# the windows of the roll close. Nothing is sent when the whole table is deleted
module DeletedFromTheBoard
  extend ActiveSupport::Concern

  included do
    before_destroy :end_the_fight_on_it, prepend: true, unless: :destroyed_by_association
    before_destroy :note_whether_on_the_board
    after_destroy_commit :send_empty_board, if: :was_on_the_board, unless: :destroyed_by_association
  end

  private

  attr_reader :was_on_the_board

  def end_the_fight_on_it
    return unless game_table.board_game_map_id == id && TurnByTurn.exists?(game_table_id:)

    TurnByTurns::Ending.new(game_table).call
    @fight_ended = true
  end

  def note_whether_on_the_board
    @was_on_the_board = game_table.board_game_map_id == id
  end

  def send_empty_board
    game_table.reload
    BoardMapChanger.send_board(game_table)
    BoardMapChanger.send_board(game_table, game_master: true)
    BoardTokensSender.new(game_table).send_own_tokens_to_every_player
    tell_the_end_of_the_fight if @fight_ended
  end

  def tell_the_end_of_the_fight
    TurnByTurns::StripSender.new(game_table).to_everyone
    TurnByTurns::InitiativePromptsSender.new(game_table).call
  end
end
