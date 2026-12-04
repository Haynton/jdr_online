module BadgesHelper
  # Pill shape, uppercase and tonal colors: a badge must never be mistaken for a button,
  # so solid primary stays reserved to buttons
  BADGE_BASE_CLASSES = %w[
    inline-flex items-center rounded-full px-2.5 py-1 text-[11px] leading-4 font-bold tracking-wide uppercase
  ].join(" ").freeze

  # The inner ring draws the pill on a card: in the dark theme the badge backgrounds alone
  # are almost the card color (1.18 and 1.04), the ring at 50 % of the text color reaches 3.49 and 3.78
  BADGE_VARIANT_CLASSES = {
    game_master: "bg-primary-soft text-primary-soft-ink ring-1 ring-inset ring-primary-soft-ink/50",
    player: "bg-success-bg text-success-ink ring-1 ring-inset ring-success-ink/50",
    # Same gold as the game master badge: the invitation calls for an action, like the gold dot of the navigation
    invitation: "bg-primary-soft text-primary-soft-ink ring-1 ring-inset ring-primary-soft-ink/50",
    # Neutral: an invitation not answered yet is neither good nor bad news
    pending: "bg-surface-raised text-ink ring-1 ring-inset ring-ink/30",
    # Something granted in play, on the card of a player in the narration (the inspiration: game_rooms/_story_card)
    granted: "bg-primary-soft text-primary-soft-ink ring-1 ring-inset ring-primary-soft-ink/50",
    # What a choice of the windows of the turn spends (« Action », « Action bonus »), at the top right of its tile
    cost: "bg-primary-soft text-primary-soft-ink ring-1 ring-inset ring-primary-soft-ink/50",
    # A roll against the difficulty the game master set (RollRequestAnswer#outcome)
    success: "bg-success-bg text-success-ink ring-1 ring-inset ring-success-ink/50",
    failure: "bg-error-bg text-error-ink ring-1 ring-inset ring-error-ink/50"
  }.freeze

  def badge_classes(variant)
    "#{BADGE_BASE_CLASSES} #{BADGE_VARIANT_CLASSES.fetch(variant)}"
  end
end
