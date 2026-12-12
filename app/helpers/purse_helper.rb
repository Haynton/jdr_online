# The purse of a character in the game room (game_rooms/panels/_purse_coins, _purse): its coins struck in the metal
# their template declares (coin_metal: copper, silver...; the gold of the app without one), faded while the purse has
# none of it
module PurseHelper
  COIN_CLASSES = "relative flex size-11 items-center justify-center rounded-full text-[11px] font-extrabold " \
                 "tracking-wide uppercase ring-2 shadow-[inset_0_-3px_0_rgb(0_0_0/0.15)]".freeze
  # Written in full: Tailwind finds only whole class names
  METAL_CLASSES = {
    "copper" => "bg-coin-copper text-coin-copper-ink ring-coin-copper-ink/45",
    "silver" => "bg-coin-silver text-coin-silver-ink ring-coin-silver-ink/45",
    "electrum" => "bg-coin-electrum text-coin-electrum-ink ring-coin-electrum-ink/45",
    "gold" => "bg-coin-gold text-coin-gold-ink ring-coin-gold-ink/45",
    "platinum" => "bg-coin-platinum text-coin-platinum-ink ring-coin-platinum-ink/45"
  }.freeze
  NO_METAL_CLASSES = "bg-primary-soft text-primary-soft-ink ring-brass/60".freeze
  COIN_RIM_CLASSES = "pointer-events-none absolute inset-[3px] rounded-full border border-dashed border-current " \
                     "opacity-35".freeze
  # The small coin of a choice of « Dépenser »
  COIN_DOT_CLASSES = "size-3 shrink-0 rounded-full ring-1".freeze
  COUNT_CLASSES = "max-w-full truncate text-base leading-none font-extrabold tabular-nums".freeze
  # The coin chosen to spend: a pill of the segmented control, like the choice of the theme (shared/_theme_selector)
  SPEND_CHOICE_CLASSES = "flex h-7 cursor-pointer items-center justify-center gap-1.5 rounded-md px-2.5 text-xs " \
                         "font-semibold text-ink uppercase has-checked:bg-surface has-checked:font-extrabold " \
                         "has-checked:shadow-sm has-focus-visible:outline-2 has-focus-visible:outline-focus-ring".freeze

  def purse_coin_classes(field, count)
    "#{COIN_CLASSES} #{purse_metal_classes(field)} #{'opacity-40' if count.zero?}"
  end

  def purse_coin_dot_classes(field, count)
    "#{COIN_DOT_CLASSES} #{purse_metal_classes(field)} #{'opacity-40' if count.zero?}"
  end

  def purse_count_classes(count)
    "#{COUNT_CLASSES} #{count.zero? ? 'text-muted' : 'text-ink'}"
  end

  private

  def purse_metal_classes(field)
    METAL_CLASSES.fetch(field["coin_metal"], NO_METAL_CLASSES)
  end
end
