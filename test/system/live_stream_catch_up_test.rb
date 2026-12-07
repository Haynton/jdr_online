require "application_system_test_case"

# What a page caught up after a lost connection shows (LiveStreamJournal, table_stream_source.js): the dice of a roll
# missed stand on their result, without falling again; a page seen again asks for what it missed; the waiting page,
# whose missed messages are no longer kept, is visited again
class LiveStreamCatchUpLiveTest < ApplicationSystemTestCase
  include LostLiveMessages

  setup do
    @player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot, locale: "fr")
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @participation = @game_table.participations.create!(user: @player, role: :player)
    @participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
  end

  test "the dice of a roll missed stand on their result once caught up" do
    open_room_as_the_player
    drop_what_the_streams_receive
    send_dice_to_the_player
    wait_until_dropped
    assert_no_selector "##{DiceRollCardsHelper::STAGE_ID} *", visible: :all

    connect_the_streams_again

    assert_selector "##{DiceRollCardsHelper::STAGE_ID} [data-caught-up][data-settled]", visible: :all
  end

  test "the dice of a roll received live still fall" do
    open_room_as_the_player
    send_dice_to_the_player

    assert_selector "##{DiceRollCardsHelper::STAGE_ID} [data-controller~=dice-roll-animation]", visible: :all
    assert_no_selector "##{DiceRollCardsHelper::STAGE_ID} [data-caught-up]", visible: :all
  end

  test "a page seen again asks for the message it missed, with no other one to tell it" do
    open_room_as_the_player
    drop_what_the_streams_receive
    ChatMessage.post(@game_table, @game_master, "Un bruit sourd.")
    wait_until_dropped
    stop_dropping
    assert_no_selector "#game-room-chat-feed li", text: "Un bruit sourd."

    execute_script("document.dispatchEvent(new Event('visibilitychange'))")

    assert_selector "#game-room-chat-feed li", text: "Un bruit sourd.", count: 1
  end

  test "a room whose missed messages are no longer kept draws again what it missed, the name of the table too" do
    open_room_as_the_player
    drop_what_the_streams_receive
    @game_table.update!(name: "La Crypte oubliée")
    TableFaceSender.new(@game_table).show_the_name
    Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "nothing")
    wait_until_dropped
    LiveStreamMessage.where(game_table: @game_table).where("content LIKE ?", "%game-room-name%").delete_all

    connect_the_streams_again

    assert_selector "#game-room-name", text: "La Crypte oubliée", visible: :all
  end

  test "the waiting page whose missed messages are no longer kept is visited again: the table ready, Aria joins it" do
    @game_table.update!(status: GameTable::DRAFT_STATUS)
    sign_in_as_the_player
    visit game_table_waiting_room_path(@game_table)
    assert_selector "table-stream-source[connected]", visible: false, count: 1
    drop_what_the_streams_receive
    @game_table.finish_creation!
    refresh = LiveStreamMessage.where(game_table: @game_table).order(:position).last
    Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "nothing")
    wait_until_dropped
    refresh.delete

    connect_the_streams_again

    assert_current_path game_table_path(@game_table)
  end

  private

  def send_dice_to_the_player
    roll = DiceRolls::Animation.params(DiceRolls::Roller.new(count: 2, sides: 6).call).stringify_keys
    html = ApplicationController.render(partial: "shared/dice_roll_card", locals: { roll:, stays: true },
                                        formats: [:html])
    Turbo::StreamsChannel.broadcast_update_to(@game_table, @participation, target: DiceRollCardsHelper::STAGE_ID, html:)
  end

  def open_room_as_the_player
    sign_in_as_the_player
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
  end

  def sign_in_as_the_player
    visit new_user_session_path
    fill_in "user_email", with: "joueur@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
