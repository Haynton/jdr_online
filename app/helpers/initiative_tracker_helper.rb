# The panel of the initiatives of the players, for the game master during the preparation of a turn by turn with rolls
# (game_rooms/_initiative_tracker, decision of Anthony, 5 December: « un panneau qui montrait les résultats de
# l'initiative des joueurs pour le MJ et ceux encore en attente »), drawn like the follow-up of « Demander un jet »
module InitiativeTrackerHelper
  # The players in the fight, in the order; nobody when the panel does not show (a player, the turns running, no roll)
  def initiative_tracker_players(game_room)
    return [] unless initiative_tracker_shown?(game_room)

    in_fight, = combat_order_parts(game_room)
    in_fight.select { |group| group.side == :player }
  end

  # « 2 en attente », « Tout le monde a lancé »
  def initiative_tracker_status(players)
    awaited_count = players.count { |group| group.initiative.nil? }
    return t("game_rooms.initiative_tracker.all_rolled") if awaited_count.zero?

    t("game_rooms.initiative_tracker.awaited", count: awaited_count)
  end

  def initiative_tracker_label(game_table)
    t("game_rooms.initiative_tracker.title", label: game_table.dice_rolls.dig("initiative", "label"))
  end

  private

  def initiative_tracker_shown?(game_room)
    return false unless game_room.game_master? && game_room.game_table.turn_by_turn&.preparing?

    TurnByTurns::AwaitedInitiative.new(game_room.game_table).awaiting_rolls?
  end
end
