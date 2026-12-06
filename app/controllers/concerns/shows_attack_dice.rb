# A player's weapon attack done (WeaponAttacksController, OpportunityAttacksController): the hit points of its target
# and the window of its dice to the game master, the window of its dice to the player in the answer
# (weapon_attacks/_roll_window)
module ShowsAttackDice
  extend ActiveSupport::Concern

  private

  def send_the_attack_to_the_game_master(result)
    streams = render_to_string(partial: "game_tables/board_tokens/hit_points/streams", formats: [:turbo_stream],
                               locals: { token: result.target })
    Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
                                              content: streams + attack_dice_stream(result, game_master: true))
  end

  def attack_dice_stream(result, game_master:)
    render_to_string(partial: "game_tables/board_tokens/weapon_attacks/roll_window_stream",
                     formats: [:turbo_stream], locals: { chat_message: result.chat_message, game_master: })
  end
end
