require "application_system_test_case"

# The chat of the game room, live: a message written by one person shows at once in the room of the others
# (GameTableChannel), with its line breaks (Shift + Enter; Enter sends), the field is emptied and keeps the focus. Two browsers, one per person
class GameRoomChatLiveTest < ApplicationSystemTestCase
  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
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
    assert_equal "", find("#game-room-chat-form textarea[name='chat_message[body]']").value
    assert_selector "#game-room-chat-feed li", text: "Une seule fois.", count: 1
    assert_equal 1, @game_table.chat_messages.where(body: "Une seule fois.").count
  end

  test "an event sent live reads in the language of each reader" do
    @player.update!(locale: "en")
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    ChatMessage.record_event(@game_table, :item_given, item: "Dague", character: "Aria", count: 3)

    assert_selector "#game-room-chat-feed li", text: "Le MJ a donné 3 × « Dague » à Aria."
    using_session(:player) do
      assert_selector "#game-room-chat-feed li", text: "The GM gave 3 × “Dague” to Aria."
      assert_no_selector "#game-room-chat-feed [data-chat-language=fr]", visible: :all
    end
  end

  test "« Message privé » on the quick sheet of a player starts the field with « /mp », the message reaches them" do
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    find("button[data-combat-strip-target=portrait][aria-label^=Aria]").click
    within("#combat-sheet-character-#{@game_table.characters.find_by!(name: 'Aria').id}") { click_on "Message privé" }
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
    assert_selector "#combat-presence-#{player.id} + span[title='Dans la salle']", visible: true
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

  test "a message that comes while the chat is folded is counted, then shown after a line once unfolded" do
    open_room_as("maitre")
    find("[data-chat-island-target=toggle]").click
    assert_selector "#game-room-chat-body", visible: :hidden

    ChatMessage.post(@game_table, @player, "Je fouille le coffre.")
    ChatMessage.post(@game_table, @player, "Il y a une clé !")

    assert_selector "[data-chat-feed-target=badge]", text: "2"
    assert_selector "#game-room-chat-unread", text: "2 nouveaux messages", visible: :all

    find("[data-chat-island-target=toggle]").click

    assert_no_selector "[data-chat-feed-target=badge]"
    assert_selector "#game-room-chat-feed li[data-chat-divider] + li", text: "Je fouille le coffre."
  end

  test "what came while the reader was away is still unread back in the room" do
    open_room_as("maitre")
    find("[data-chat-island-target=toggle]").click
    visit game_tables_path

    ChatMessage.post(@game_table, @player, "Tu reviens bientôt ?")
    visit game_table_path(@game_table)

    assert_selector "[data-chat-feed-target=badge]", text: "1"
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
    assert_selector "turbo-cable-stream-source[connected]", visible: false, count: 3
  end
end
