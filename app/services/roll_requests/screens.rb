module RollRequests
  # What a roll asked by the game master shows, sent live: the window of each player (game_rooms/_roll_request_prompt,
  # on their own stream) and the follow-up of the game master (game_rooms/_roll_request_tracker, on theirs). Asked or
  # closed, every player of the table gets their window again: the one of a request just closed goes. Rolled, only
  # the player who rolled sees their result: the window of another one, maybe closed, stays as it is
  class Screens
    # The window of a player while a roll waits for them; the follow-up of the game master
    def self.current_streams(game_room, _shown)
      helpers = ApplicationController.helpers
      if game_room.game_master?
        return [{ action: :replace, target: RollRequestsHelper::TRACKER_ID, method: :morph,
                  partial: "game_rooms/roll_request_tracker",
                  locals: { request: helpers.followed_roll_request(game_room) } }]
      end

      [{ action: :replace, target: RollRequestsHelper::PROMPT_ID, partial: "game_rooms/roll_request_prompt",
         locals: { answer: helpers.awaited_roll_answer(game_room) } }]
    end

    def initialize(game_table)
      @game_table = game_table
    end

    def show(request)
      @game_table.in_its_language do
        @game_table.participations.player.accepted.includes(:user, :character).find_each do |player|
          to_player(player, RollRequestAnswer.awaited_by(player))
        end
        to_game_master(request)
      end
    end

    def rolled(answer)
      @game_table.in_its_language do
        to_player(answer.participation, answer) unless answer.creature?
        to_game_master(answer.roll_request)
      end
    end

    private

    def to_player(player, answer)
      Turbo::StreamsChannel.broadcast_replace_to(@game_table, player, target: RollRequestsHelper::PROMPT_ID,
                                                                      partial: "game_rooms/roll_request_prompt",
                                                                      locals: { answer: })
    end

    def to_game_master(request)
      Turbo::StreamsChannel.broadcast_replace_to(
        @game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
        target: RollRequestsHelper::TRACKER_ID, attributes: { method: :morph },
        partial: "game_rooms/roll_request_tracker",
        locals: { request: request.closed? ? still_open : request }
      )
    end

    # A request closed (RollRequests::Closer) may have opened another as it closed (a concentration save after a
    # breath): its follow-up stays shown
    def still_open
      @game_table.roll_requests.open.last
    end
  end
end
