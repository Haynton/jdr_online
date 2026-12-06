module RollRequests
  # Who reads the result of a roll asked by the game master in the feed (RollRequest#result_seen_by): the whole table,
  # the player who rolled and the game master (a private line between them), or the game master alone
  class Audience
    def initialize(request, player)
      @request = request
      @player = player
    end

    # The options of ChatMessage.record_event for the line of the result
    def line
      case @request.result_seen_by
      when "game_master" then { game_master_only: true }
      when "roller" then { between: [@player, game_master] }
      else {}
      end
    end

    # The line of an answer: a creature's rolls are the game master's, never shown to the players
    def line_of(answer)
      answer.creature? ? { game_master_only: true } : line
    end

    # Whether the player sees their own result in their window: not when the game master keeps it for themselves
    def shown_to_player?
      @request.result_seen_by != "game_master"
    end

    private

    def game_master
      @request.game_table.participations.game_master.first
    end
  end
end
