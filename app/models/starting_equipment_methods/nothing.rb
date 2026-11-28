module StartingEquipmentMethods
  # No starting equipment at all, neither items nor gold (decision of 28 November, a choice the game master asked for):
  # no list offers an option, and the step of the equipment shows only when the level gives magic items
  # (CreationStepBehaviors::ChoosesEquipment#shown?)
  class Nothing < Base
    KEY = "nothing".freeze

    def offered_options(_options)
      []
    end

    def keeps_gold?
      false
    end

    def gives_equipment?
      false
    end
  end
end
