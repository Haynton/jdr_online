# What play changes on an NPC or an enemy (its hit points, its temporary hit points, its conditions), saved on its
# character, sent at once to the pages of the game master alone (GameTableChannel, the audience of the game master: the
# players see neither the hit points of a creature nor the ring of its portrait): the tab « En jeu » of its window and
# each of its tokens on the board (game_tables/npcs/_vitals_streams), whichever was used to change them
module SharesCreatureVitals
  extend ActiveSupport::Concern

  private

  def share_creature_vitals(character)
    streams = render_to_string(partial: "game_tables/npcs/vitals_streams", formats: [:turbo_stream],
                               locals: { character: })
    Turbo::StreamsChannel.broadcast_stream_to(character.game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
                                              content: streams)
    render turbo_stream: streams
  end
end
