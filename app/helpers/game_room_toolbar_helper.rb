# The classes of the bar of tools of the game room (game_rooms/_toolbar, game_rooms/_toolbar_view_tools), written
# once: its width that slides, its tools, their names
module GameRoomToolbarHelper
  # From 768 px, while the card of a player is at the bottom of the room (game_rooms/_story_card, decision of Anthony,
  # 4 December): the card opens their panels, the bar keeps the zoom alone, and goes while no map is on the board
  GIVEN_TO_CARD_CLASSES = "md:group-has-[#game-room-story-card]/room:hidden".freeze
  # The room is found by its controller: a class with a slash (group/room) would need escaping, read badly by Tailwind
  EMPTY_BESIDE_CARD_CLASSES = %w[
    md:[[data-controller~=room-board]:has(#game-room-story-card):not(:has([data-board-zoom-target=map]))_&]:hidden
  ].join(" ").freeze

  # The zoom alone, while the card of a player is at the bottom of the room (decision of Anthony, 4 December: « bouton
  # de zoom sans label resserré en haut à gauche de l'écran »): the bar moves to the top left, in a row, its tools
  # squares of 32 px without their names, never unfolding. Classes of the room's card (group-has, an id: they win over
  # those of the bar centred on the left and over its unfolding)
  BESIDE_CARD_BAR_CLASSES = %w[
    md:group-has-[#game-room-story-card]/room:top-4 md:group-has-[#game-room-story-card]/room:translate-y-0
    md:group-has-[#game-room-story-card]/room:w-auto md:group-has-[#game-room-story-card]/room:flex-row
    md:group-has-[#game-room-story-card]/room:gap-0.5 md:group-has-[#game-room-story-card]/room:p-1
  ].join(" ").freeze
  BESIDE_CARD_ROW_CLASSES = "md:group-has-[#game-room-story-card]/room:flex-row".freeze
  BESIDE_CARD_TOOL_CLASSES = %w[
    md:group-has-[#game-room-story-card]/room:size-8 md:group-has-[#game-room-story-card]/room:justify-center
    md:group-has-[#game-room-story-card]/room:px-0
  ].join(" ").freeze
  BESIDE_CARD_LABEL_CLASSES = "md:group-has-[#game-room-story-card]/room:hidden".freeze
  # The zoom, 32 px high from 768 px: used less than the panels, it gives the bar its room (decision of 5 December)
  VIEW_TOOL_CLASSES = "md:h-8".freeze

  # The bar of tools from 768 px (game_rooms/_toolbar): 60 px wide while folded, like the islands at the top are high
  # (decision), its icons centred; it unfolds to
  # 240 px when it is hovered (after 150 ms, so that it never opens when the mouse only passes) or when the keyboard is
  # in it (a visible focus only: a panel closed with the mouse gives the focus back to its tool without a ring), and
  # folds back once a tool is chosen, until the mouse leaves it (data-retracted, game_room_panels_controller.js).
  # Hovering it can be turned off in the display of the settings of the game (data-hover-off,
  # toolbar_hover_controller.js): the keyboard still unfolds it.
  # Decision of 26 November (Anthony's request, smoother): only the width of the bar slides, in 200 ms, the names
  # wait in place, cut by its edge, and fade in once it is open; no slide if the device asks for less motion
  TOOLBAR_WIDTH_CLASSES = %w[
    md:w-15 md:overflow-x-hidden md:overflow-y-auto motion-safe:md:transition-[width] md:duration-200 md:ease-out
    md:[&:hover:not([data-retracted]):not([data-hover-off])]:w-60
    md:[&:hover:not([data-retracted]):not([data-hover-off])]:delay-150
    md:[&:has(:focus-visible):not([data-retracted])]:w-60
  ].join(" ").freeze
  # A tool of the bar: a square of 44 px on a phone; from 768 px, the whole width of the bar (46 px folded) and 40 px
  # high (decision of 5 December, a bar more compact: 44 before), its icon 13 px from its left edge, centred in the
  # folded bar and its name beside it
  TOOLBAR_TOOL_CLASSES = %w[
    relative flex size-11 shrink-0 items-center justify-center rounded-lg text-muted transition-colors
    md:h-10 md:w-full md:justify-start md:px-[13px]
    hover:bg-surface-raised hover:text-ink aria-expanded:bg-surface-raised aria-expanded:text-ink
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The name of a tool, beside its icon, always in place (cut by the edge of the folded bar), faded in once the bar is
  # open; read by screen readers through the aria-label of the tool. Not on a phone
  TOOLBAR_LABEL_CLASSES = %w[
    hidden ml-3 min-w-0 text-sm font-medium whitespace-nowrap opacity-0 md:block
    motion-safe:transition-opacity motion-safe:duration-150
    md:group-[:hover:not([data-retracted]):not([data-hover-off])]/bar:opacity-100
    md:group-[:hover:not([data-retracted]):not([data-hover-off])]/bar:delay-200
    md:group-[:has(:focus-visible):not([data-retracted])]/bar:opacity-100
  ].join(" ").freeze
end
