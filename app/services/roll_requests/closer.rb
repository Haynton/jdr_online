module RollRequests
  # The game master closes their request: the windows of the players who have not rolled close, the follow-up goes
  class Closer
    def initialize(game_master, request)
      @game_master = game_master
      @request = request
    end

    def call
      raise DiceRolls::Roller::InvalidRoll, "only the game master closes it" unless @game_master.game_master?
      raise DiceRolls::Roller::InvalidRoll, "another table" unless @request.game_table_id == @game_master.game_table_id

      SaveDamage.new(@request, closing: true).call unless @request.closed?
      @request.update!(closed_at: Time.current) unless @request.closed?
      Screens.new(@request.game_table).show(@request)
    end
  end
end
