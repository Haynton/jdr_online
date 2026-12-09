# Hit points typed by the game master (game_rooms/vitals/_typed_hit_points), taken as damage or given back as a heal:
# one click for 23 points instead of 23 on −
module TypedHitPoints
  MOST_TYPED = 999

  # The change asked, signed, or nil when nothing was typed
  def typed_hit_points_delta
    amount = Integer(params[:typed_amount].to_s, exception: false)&.clamp(0, MOST_TYPED)
    return unless amount&.positive?

    params[:typed_direction] == "heal" ? amount : -amount
  end
end
