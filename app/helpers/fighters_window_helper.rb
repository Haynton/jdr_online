# The window of the fighters, opened by « +N » of the strip (game_rooms/_fighters_window; idea of Anthony,
# 5 December: « au lieu que ça s'ouvre dans une petite card, on aurait au milieu de l'écran toutes les thumbnails […]
# on peut réarranger l'ordre en drag and drop, et il y a un petit scroll à la manière des vignettes de couverture »)
module FightersWindowHelper
  WINDOW_ID = "game-room-fighters-window".freeze
  TILE_CLASSES = "flex cursor-pointer rounded-xl outline-offset-2 select-none focus-visible:outline-2 " \
                 "focus-visible:outline-focus-ring in-data-reordering:cursor-grab in-data-reordering:touch-none " \
                 "in-data-dragged:opacity-50".freeze

  # Everyone in the fight, in the order (the one in the card in the middle too); at rest, everyone the strip shows
  def fighters_window_groups(game_room)
    in_fight, = combat_order_parts(game_room)
    in_fight
  end

  # « Ordre des combattants » while a turn by turn goes on, « Combattants » at rest
  def fighters_window_title(game_room)
    key = combat_turn_by_turn?(game_room) ? "title_turns" : "title"
    t("game_rooms.fighters_window.#{key}")
  end
end
