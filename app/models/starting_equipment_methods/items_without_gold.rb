module StartingEquipmentMethods
  # The options with items, without the little gold that comes with them (decision of 28 November, a choice the game
  # master asked for): the page shows no gold, the rule of the starting gold gives none
  class ItemsWithoutGold < ItemsOnly
    KEY = "items_without_gold".freeze

    def offered_options(options)
      super.map { |option| option.except("gold") }
    end

    def keeps_gold?
      false
    end
  end
end
