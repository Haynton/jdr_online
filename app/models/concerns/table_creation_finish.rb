# The steps of the creation of a table, its end, and who hears of it at once
module TableCreationFinish
  extend ActiveSupport::Concern

  class_methods do
    # The step that comes after this one, skipping the steps of a later milestone
    def next_creation_step(step)
      GameTable::AVAILABLE_CREATION_STEPS[GameTable::AVAILABLE_CREATION_STEPS.index(step) + 1]
    end
  end

  # Where "Resume the creation" leads: the step reached, or the last one before it that exists already
  def resume_creation_step
    reached_steps = GameTable::CREATION_STEPS.first(creation_step.to_i.clamp(1, GameTable::CREATION_STEPS.size))
    (reached_steps & GameTable::AVAILABLE_CREATION_STEPS).last
  end

  # Never goes back: taking up an earlier step again keeps the progress made
  def reach_creation_step(step)
    step_number = GameTable::CREATION_STEPS.index(step) + 1
    update!(creation_step: step_number) if step_number > creation_step.to_i
  end

  # The last step: the table is ready, players may join it.
  # The players waiting for the table (the waiting page listens to it, GameTableChannel) are sent on to their
  # character at once: the page refreshes and its controller sends them there. The invited players hear of it by
  # TableBroadcasts
  def finish_creation!
    update!(status: GameTable::READY_STATUS, creation_step: GameTable::CREATION_STEPS.size)
    Turbo::StreamsChannel.broadcast_refresh_to(self)
  end
end
