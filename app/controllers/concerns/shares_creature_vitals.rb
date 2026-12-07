# What play changes on an NPC or an enemy, sent to the pages of the game master alone (game_tables/npcs/_vitals_streams)
module SharesCreatureVitals
  extend ActiveSupport::Concern

  private

  def share_creature_vitals(character)
    render turbo_stream: send_creature_vitals_to_the_game_master(character)
  end

  # Without answering: for a change made by the player of a companion, whose own answer is something else
  def send_creature_vitals_to_the_game_master(character)
    streams = render_to_string(partial: "game_tables/npcs/vitals_streams", formats: [:turbo_stream],
                               locals: { character: })
    Turbo::StreamsChannel.broadcast_stream_to(character.game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
                                              content: streams)
    streams
  end
end
