# What a player changes of their character from the room (an armour worn, a weapon drawn, a potion drunk, a spell
# slot spent) goes to the whole table (its armour class, its attacks, its slots, its speed;
# game_tables/character_vitals/_streams), and what is left of its moves to its player and the game master, on its
# turn. Returns the streams sent, for the answer
module SharesCharacterChanges
  extend ActiveSupport::Concern

  private

  def share_the_new_values(character)
    shared = render_to_string(partial: "game_tables/character_vitals/streams", formats: [:turbo_stream],
                              locals: { character: character })
    Turbo::StreamsChannel.broadcast_stream_to(@participation.game_table, content: shared)
    TurnByTurns::MovementSender.new(@participation.game_table).after_inventory_change(character)
    shared
  end
end
