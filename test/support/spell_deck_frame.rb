# The deck of spells of the game room is loaded in its frame once opened (game_rooms/_spell_deck_on_opening): the room
# is read, then the deck its frame asks for, as the browser does
module SpellDeckFrame
  def open_the_room_and_its_spell_deck
    get game_table_path(@game_table)
    frame = css_select("turbo-frame##{SpellDecksHelper::CONTENT_FRAME_ID}[src][loading=lazy]").first
    assert frame, "the room draws the frame of the deck"
    get frame["src"], headers: { "Turbo-Frame" => SpellDecksHelper::CONTENT_FRAME_ID }
    assert_response :ok
  end
end
