# « Hors combat » at the end of the fighters while the turns run (game_rooms/_out_of_fight_button, _out_of_fight):
# a square of 44 px round by 8 px like « +N » and the portraits, its count in a brass dot like the bell's, which
# opens the list of those out of the fight
module OutOfFightHelper
  LIST_ID = "game-room-out-of-fight".freeze
  BUTTON_CLASSES = %w[
    relative flex size-11 cursor-pointer items-center justify-center rounded-lg border border-line bg-surface
    text-muted shadow-md transition-colors hover:bg-surface-raised hover:text-ink aria-expanded:bg-surface-raised
    aria-expanded:text-ink focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # A fighter of the list, its picture and its name, which opens its quick sheet (the game master); its whole row lit
  # on hover, like a line of a menu
  FIGHTER_BUTTON_CLASSES = %w[
    flex min-w-0 flex-1 cursor-pointer items-center gap-3 rounded-lg p-1 text-left transition-colors
    hover:bg-surface-raised aria-expanded:bg-surface-raised focus-visible:outline-2 focus-visible:outline-offset-2
    focus-visible:outline-focus-ring
  ].join(" ").freeze
  COUNT_CLASSES = %w[
    absolute -top-1.5 -right-1.5 h-4 min-w-4 rounded-full bg-brass px-1 text-center text-[10px] leading-4 font-bold
    text-page tabular-nums ring-2 ring-surface
  ].join(" ").freeze
end
