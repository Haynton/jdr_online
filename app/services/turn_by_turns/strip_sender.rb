# The strip of the fighters drawn again for each person in the room. Each strip drawn is kept (drawn_for): the page
# that asked for the change gets the same one in its answer, without drawing it a second time (the strip of the game
# master holds a quick sheet for every fighter: drawn seven times at each turn for a table of five players, before).
# The strips of a sender read the tokens and work out each fighter once (CombatStrip::Roster)
module TurnByTurns
  class StripSender
    def initialize(game_table)
      @game_table = game_table
      @drawn = {}
      @combat_roster = CombatStrip::Roster.new(game_table)
    end

    # The strip already drawn for this participation by this sender, nil when none was
    def drawn_for(participation)
      @drawn[participation.id]
    end

    def to_everyone
      to_game_master
      to_players
    end

    # A change of the board (a token put, shown, hidden, renamed or taken away; never a move): every strip, in or out
    # of a turn by turn, the players' too, which show the creatures they see (« il faut résoudre le problème
    # d'actualisation de la barre du joueur », Anthony, 5 December: out of the turns, a creature shown or hidden
    # reached a player's strip only when their page was loaded again)
    def after_board_change(rolled: nil)
      to_game_master(rolled:)
      to_players
    end

    def to_game_master(rolled: nil)
      participation = @game_table.participations.includes(:user).find_by(role: :game_master)
      send_to(participation, GameTableChannel::GAME_MASTER_AUDIENCE, rolled:) if participation
    end

    def to_players
      @game_table.participations.player.accepted.includes(:user).each do |participation|
        send_to(participation, participation)
      end
    end

    def self.current_streams(_game_room, _shown)
      [{ action: :replace, target: "game-room-combat-strip", partial: "game_rooms/combat_strip",
         locals: { rolled: nil } }]
    end

    private

    def send_to(participation, audience, rolled: nil)
      forget_the_turn_by_turn(participation)
      @game_table.in_its_language do
        html = @drawn[participation.id] = draw_for(participation, rolled)
        Turbo::StreamsChannel.broadcast_replace_to(@game_table, audience, target: "game-room-combat-strip", html:)
      end
    end

    def draw_for(participation, rolled)
      ApplicationController.render(partial: "game_rooms/combat_strip", locals: { rolled: }, formats: [:html],
                                   assigns: { game_room: GameRoom.new(participation, combat_roster: @combat_roster) })
    end

    # Read afresh before drawing: the table of the participation may be another copy in memory
    def forget_the_turn_by_turn(participation)
      [@game_table, participation.game_table].uniq(&:object_id).each(&:forget_the_turn_by_turn)
    end
  end
end
