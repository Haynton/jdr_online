# The state of the game in progress (game_tables.play_state), one key per feature: a key is always changed through
# change_play_state, under the lock of the table, because a JSON column is written whole and would lose the other keys
module TablePlayState
  extend ActiveSupport::Concern

  def change_play_state(key)
    with_lock do
      changed = yield(play_state.fetch(key, {}))
      update!(play_state: changed.blank? ? play_state.except(key) : play_state.merge(key => changed))
    end
  end

  def jukebox_state
    play_state.fetch("jukebox", {})
  end
end
