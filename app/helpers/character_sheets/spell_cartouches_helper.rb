module CharacterSheets
  # The cartouche at the foot of a big card of a spell (game_tables/character_steps/spells/_cartouche)
  module SpellCartouchesHelper
    # The button at the foot of a big card (« Lancer », « Mettre dans ma main »), in the ink of its school, framed by
    # stepped corners like those of the card, joined by a line (decisions of Anthony, 8 December: the card's style)
    CARTOUCHE_BUTTON_CLASSES = %w[
      group relative inline-flex items-center justify-center text-(--tone) text-[11px] font-bold tracking-[0.16em]
      uppercase enabled:hover:[--line-art:var(--tone)] disabled:cursor-default data-taken:text-muted
      focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
    ].join(" ").freeze
    # Its corners, as large as --corner, the lower ones on those of the card
    CARTOUCHE_CORNER_CLASSES = ["top-0 left-0", "top-0 right-0 -scale-x-100", "bottom-0 left-0 -scale-y-100",
                                "bottom-0 right-0 -scale-100"].freeze
    # The lines that join the corners: where their stroke ends (13 and 1 of their box of 14), as thick
    CARTOUCHE_EDGE_CLASSES = [
      "top-[calc(var(--corner)/28)] inset-x-[calc(var(--corner)*13/14)] h-[calc(var(--corner)/14)]",
      "bottom-[calc(var(--corner)/28)] inset-x-[calc(var(--corner)*13/14)] h-[calc(var(--corner)/14)]",
      "left-[calc(var(--corner)/28)] inset-y-[calc(var(--corner)*13/14)] w-[calc(var(--corner)/14)]",
      "right-[calc(var(--corner)/28)] inset-y-[calc(var(--corner)*13/14)] w-[calc(var(--corner)/14)]"
    ].freeze
  end
end
