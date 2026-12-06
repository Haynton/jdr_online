# A creature saved, deleted or defeated from a window of the game room: the parts of the room that show it, sent to
# who sees them (the list « Personnages » and the tokens of the game master, the strips and the tokens of everyone)
class CreatureChangesSender
  def initialize(game_table)
    @game_table = game_table
  end

  def call
    NpcListSender.new(@game_table).call
    TurnByTurns::StripSender.new(@game_table).to_everyone
    send_tokens if @game_table.board_game_map
  end

  private

  def send_tokens
    sender = BoardTokensSender.new(@game_table)
    sender.call
    sender.send_game_master_tokens
  end
end
