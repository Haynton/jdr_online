# The window « Objets » of the card of a player's turn (game_tables/board_tokens/item_uses/new): the items of the bag
# to use, one per line, how many and the action of the turn each spends (ItemUses), then the weapons to draw or stow
# (the tiles of TurnWindowsHelper)
module ItemUsesHelper
  FRAME = "turn-item-uses".freeze

  # The button « Objets » of the card of the turn: a player's character of a template that says how items are used
  def item_uses_offered?(token)
    token.character.pc? && token.character.game_table.item_uses.offered?
  end

  # Every action of the turn it would spend is used: the button stays, greyed, saying why
  def item_uses_spent?(token)
    token.character.game_table.item_uses.turn_actions.all? { |key| token.turn_action_spent?(key) }
  end

  # Why « Objets » greys: every action it would spend used, or nothing it can do now (no item to use whose action is
  # left, no weapon to draw or stow); nil while something is left
  def item_uses_greyed_reason(token)
    return t("game_rooms.turn_panel.item_uses.spent") if item_uses_spent?(token)

    t("game_rooms.turn_panel.item_uses.nothing") unless anything_to_use?(token)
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

  # On the right of its line: « ×2 · Action », or « Action utilisée »
  def item_use_side_text(token, item, spent:)
    game_table = token.character.game_table
    key = game_table.item_uses.turn_action_of(item)
    return turn_window_spent_text(game_table, key) if spent

    [t("game_tables.board_tokens.item_uses.new.quantity", count: item.quantity),
     turn_window_action_name(game_table, key)].compact.join(" · ")
  end

  # On the right of a weapon to draw or stow: the action of the turn it takes, or that it is used
  def weapon_swap_side_text(token)
    game_table = token.character.game_table
    key = game_table.item_uses.weapon_swap
    return turn_window_spent_text(game_table, key) if token.turn_action_spent?(key)

    turn_window_action_name(game_table, key)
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

  def anything_to_use?(token)
    character = token.character
    item_uses = character.game_table.item_uses
    return true if usable_items(character).any? { |item| !token.turn_action_spent?(item_uses.turn_action_of(item)) }
    return false unless item_uses.weapon_swap

    swappable_weapons(character).any? { |weapon| weapon_swap_refusal(token, weapon).nil? }
  end

  def sorted_items(character)
    character.inventory_items.sort_by { |item| I18n.transliterate(item.name).downcase }
  end
end
