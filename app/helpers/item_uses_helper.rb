# The window « Inventaire » of the card of a player's turn (game_tables/board_tokens/item_uses/new, decisions of
# 4 December): the items of the bag to use, one per line, with how many, their category and the action of the turn
# each spends (ItemUses), then the weapons to draw or stow. The tiles of « Actions » (GeneralActionsHelper)
module ItemUsesHelper
  FRAME = "turn-item-uses".freeze
  ITEM_TILE_CLASSES = "flex items-start gap-3 #{GeneralActionsHelper::TILE_STATE_CLASSES}".freeze
  # « ×2 » before the name, the width of « ×99 »
  QUANTITY_CLASSES = "w-8 shrink-0 text-sm font-semibold text-muted tabular-nums".freeze
  WEAPON_LINE_CLASSES = "flex items-center gap-3 rounded-lg border border-line px-3 py-2".freeze

  # The button « Inventaire » of the card of the turn: a player's character of a template that says how items are used
  def item_uses_offered?(token)
    token.character.pc? && token.character.game_table.item_uses.offered?
  end

  # Every action of the turn it would spend is used: the button stays, greyed, saying why
  def item_uses_spent?(token)
    token.character.game_table.item_uses.turn_actions.all? { |key| token.turn_action_spent?(key) }
  end

  # By name, without the accents (as the panel « Inventaire »): « Épée » with the E
  def usable_items(character)
    sorted_items(character).reject(&:equippable?)
  end

  def swappable_weapons(character)
    sorted_items(character).select(&:weapon?)
  end

  # « Potion · un exemplaire en moins »: what it is, and that one is used up
  def item_use_details(game_table, item)
    consumed = t("game_tables.board_tokens.item_uses.new.consumed") if game_table.item_uses.consumed?(item)
    [item.properties.to_h["category"], consumed].compact_blank.join(" · ")
  end

  # Unavailable: its action of the turn used, or a cursed weapon in hand (it stays there)
  def weapon_swap_refusal(token, weapon)
    if weapon.equipped? && weapon.bound_by_curse?
      return t("game_tables.inventory_items.held_by_curse", name: weapon.name)
    end
    return unless token.turn_action_spent?(token.character.game_table.item_uses.weapon_swap)

    t("game_tables.board_tokens.item_uses.new.spent")
  end

  private

  def sorted_items(character)
    character.inventory_items.sort_by { |item| I18n.transliterate(item.name).downcase }
  end
end
