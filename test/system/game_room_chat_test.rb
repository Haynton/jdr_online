require "application_system_test_case"

# The chat of the game room, live: a message written by one person shows at once in the room of the others
# (GameTableChannel), with its line breaks (Shift + Enter; Enter sends), the field is emptied and keeps the focus. Two browsers, one per person
class GameRoomChatLiveTest < ApplicationSystemTestCase
  include LostLiveMessages

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot, locale: "fr")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
  end

  test "a message of the game master shows live in the room of the player" do
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    field = find("#game-room-chat-form textarea[name='chat_message[body]']")
    field.send_keys("Un bruit sourd résonne.", %i[shift enter], "La porte grince.")
    field.send_keys(:enter)

    assert_selector "#game-room-chat-feed li[data-own]", text: "Un bruit sourd résonne.\nLa porte grince."
    assert_equal "", find("#game-room-chat-form textarea[name='chat_message[body]']").value
    assert page.evaluate_script("document.activeElement.name === 'chat_message[body]'")

    using_session(:player) do
      assert_selector "#game-room-chat-feed li:not([data-own])", text: "Un bruit sourd résonne.\nLa porte grince."
    end
  end

  test "Enter pressed twice quickly sends the message once" do
    open_room_as("maitre")

    find("#game-room-chat-form textarea[name='chat_message[body]']").send_keys("Une seule fois.", :enter, :enter)

    assert_selector "#game-room-chat-feed li[data-own]", text: "Une seule fois."
    # Waits for the field to empty: read once, it was read before the form had cleared it
    within("#game-room-chat-form") { assert_field "chat_message[body]", with: "" }
    assert_selector "#game-room-chat-feed li", text: "Une seule fois.", count: 1
    assert_equal 1, @game_table.chat_messages.where(body: "Une seule fois.").count
  end

  test "an event sent live reads in the language of the table, for every reader" do
    @player.update!(locale: "en")
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    ChatMessage.record_event(@game_table, :item_given, item: "Dague", character: "Aria", count: 3)

    assert_selector "#game-room-chat-feed li", text: "Le MJ a donné 3 × « Dague » à Aria."
    using_session(:player) do
      assert_selector "#game-room-chat-feed li", text: "Le MJ a donné 3 × « Dague » à Aria."
    end
  end

  test "« Message privé » in the window of a player starts the field with « /mp », the message reaches them" do
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    find("button[data-combat-strip-target=portrait][aria-label^=Aria]").click
    within("#character-sheet-dialog[open]") { click_on "Message privé" }
    field = find("#game-room-chat-form textarea[name='chat_message[body]']")
    assert_equal "/mp Aria ", field.value
    field.send_keys("Le coffre est piégé.", :enter)

    assert_selector "#game-room-chat-feed li[data-own]", text: "en privé à Aria"
    assert_equal "", find("#game-room-chat-form textarea[name='chat_message[body]']").value
    using_session(:player) do
      assert_selector "#game-room-chat-feed li", text: /MJ\s+en privé à Aria.*Le coffre est piégé\./m
    end
  end

  test "someone who comes into the room is written live in the chat of the others, and their dot lights up" do
    player = @game_table.participations.find_by!(user: @player)
    open_room_as("maitre")
    assert_no_selector "#video-presence-#{player.id} + span", visible: true

    using_session(:player) { open_room_as("joueur") }

    assert_selector "#game-room-chat-feed li[data-kind=event]", text: "Aria arrive dans la salle."
    assert_selector "#video-presence-#{player.id} + span[title='Dans la salle']", visible: true
  end

  test "a message that follows one of the same author shortly after shows without its header again" do
    ChatMessage.post(@game_table, @player, "Bonsoir !")
    ChatMessage.post(@game_table, @player, "Je suis prêt.")
    ChatMessage.post(@game_table, @game_master, "Commençons.")

    open_room_as("maitre")

    lines = all("#game-room-chat-feed li[data-kind=message]")
    assert_equal [false, true, false], lines.map { |line| line.matches_css?("[data-continued]") }
    assert lines.last.matches_css?("[data-own]")
  end

  test "what came while the reader was away is shown after a line back in the room" do
    open_room_as("maitre")
    visit game_tables_path

    ChatMessage.post(@game_table, @player, "Tu reviens bientôt ?")
    visit game_table_path(@game_table)

    assert_selector "#game-room-chat-feed li[data-chat-divider] + li", text: "Tu reviens bientôt ?"
  end

  test "a tall line that arrives while the reader is at the bottom takes the feed down with it" do
    30.times { |number| ChatMessage.post(@game_table, @player, "Ligne #{number}") }
    open_room_as("maitre")

    ChatMessage.post(@game_table, @player, (1..6).map { |number| "Vers #{number}" }.join("\n"))

    assert_selector "#game-room-chat-feed li", text: "Vers 6"
    assert page.evaluate_script(<<~JS)
      (() => {
        const scroller = document.querySelector("[data-chat-feed-target=scroller]")
        return scroller.scrollHeight - scroller.scrollTop - scroller.clientHeight < 2
      })()
    JS
    assert_selector "[data-chat-feed-target=newMessagesButton]", visible: :hidden
  end

  test "a line lost while the connection was down comes back once the page is connected again, only once" do
    open_room_as("joueur")
    ChatMessage.post(@game_table, @game_master, "La porte grince.")
    assert_selector "#game-room-chat-feed li", text: "La porte grince."
    drop_what_the_streams_receive
    ChatMessage.post(@game_table, @game_master, "Un bruit sourd.")
    wait_until_dropped
    assert_no_selector "#game-room-chat-feed li", text: "Un bruit sourd."

    connect_the_streams_again

    assert_selector "#game-room-chat-feed li", text: "Un bruit sourd.", count: 1
    assert_selector "#game-room-chat-feed li", text: "La porte grince.", count: 1
  end

  test "a line lost and no longer kept: the page asks for the room again" do
    open_room_as("joueur")
    drop_what_the_streams_receive
    ChatMessage.post(@game_table, @game_master, "Un bruit sourd.")
    wait_until_dropped
    LiveStreamMessage.where(game_table: @game_table).delete_all

    connect_the_streams_again

    assert_selector "#game-room-chat-feed li", text: "Un bruit sourd.", count: 1
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end

  # The stream is subscribed once the room is open: the line sent after it reaches this browser
  def open_room_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    # The stream of the table, the one of the game master or of the player, and the personal one
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
  end
end
