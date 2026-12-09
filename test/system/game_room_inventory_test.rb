require "application_system_test_case"

# The tab « Inventaire » of the window « Ma fiche » of a player in the game room: − takes one item away and the server redraws the list in
# place, the panel open and each line still opening its details; the last one is asked first. Gold pieces are spent
# the same way, never more than the character has
class GameRoomInventoryTest < ApplicationSystemTestCase
  setup do
    player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: create_user("maitre"), role: :game_master)
    participation = @game_table.participations.create!(user: player, role: :player)
    character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @character = character
    @potion = character.inventory_items.create!(key: "potion", name: "Potion", quantity: 2,
                                                description: "Rend des points de vie.")
  end

  test "the square « Inventaire » of the card opens « Ma fiche » on its inventory, even after another tab" do
    open_room_as("joueur")
    wait_for_controller("[data-controller~=game-room-panels]", "game-room-panels")

    find("#game-room-player-turn-card a[aria-label=Inventaire]").click

    assert_selector "#game-room-panel-character[data-open] #game-room-panel-inventory:not([hidden])", text: "Potion"
    within("#game-room-panel-character[data-open]") { find("[role=tab]", text: "En jeu").click }
    page.send_keys(:escape)
    assert_no_selector "#game-room-panel-character[data-open]"

    find("#game-room-player-turn-card a[aria-label=Inventaire]").click

    assert_selector "#game-room-panel-inventory-tab[aria-selected=true]"
    assert_selector "#game-room-panel-inventory:not([hidden])", text: "Potion"
  end

  test "a player takes a potion away, then the last one after the question" do
    open_room_as("joueur")
    open_inventory

    within("#game-room-inventory") { find("button[aria-label='Retirer 1 Potion']").click }

    assert_selector "#game-room-inventory", text: "Potion"
    assert_no_selector "#game-room-inventory", text: "2 × Potion"
    assert_selector "#game-room-panel-character[data-open] #game-room-panel-inventory:not([hidden])"
    assert_selector "#game-room-inventory button[data-action='details-dialog#open']", text: "Potion"
    assert_equal 1, @potion.reload.quantity

    within("#game-room-inventory") { find("button[aria-label='Retirer 1 Potion']").click }
    within("dialog[open]") { click_on "Retirer" }

    assert_no_selector "#game-room-inventory li"
    assert_not InventoryItem.exists?(@potion.id)
  end

  test "a player spends gold pieces: too many are refused under the field, the panel stays open" do
    @character.update_columns(sheet: @character.sheet.merge("gold" => 7))
    open_room_as("joueur")
    open_inventory

    within("#game-room-inventory") do
      fill_in "inventory-value-gold", with: "9"
      page.execute_script("document.getElementById('inventory-value-gold').removeAttribute('max')")
      click_on "Retirer"
    end

    assert_selector "#inventory-value-gold-error", text: "Indiquez une somme de 1 à 7."
    within("#game-room-inventory") do
      fill_in "inventory-value-gold", with: "4"
      find("button[aria-label=\"Augmenter Pièces d'or\"]").click
      click_on "Retirer"
    end

    assert_selector "#game-room-inventory", text: /Pièces d'or\s*2/i
    assert_no_selector "#inventory-value-gold-error"
    assert_selector "#game-room-panel-character[data-open] #game-room-panel-inventory:not([hidden])"
    assert_equal 2, @character.reload.sheet["gold"]
  end

  test "a window open in the inventory stays open when the server sends the inventory again, the new item shown" do
    other = @game_table.participations.create!(user: create_user("autre"), role: :player)
    other.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Brann")
    open_room_as("joueur")
    open_inventory
    find("#game-room-inventory button[aria-label='Donner Potion à un autre joueur']").click
    assert_selector "#game-room-inventory dialog[open]"
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3

    @character.inventory_items.create!(key: "rope", name: "Corde", quantity: 1)
    InventorySender.new(@character).to_its_player

    assert_selector "#game-room-inventory button[data-item-handover-name-param=Corde]", visible: :all
    assert_selector "#game-room-inventory dialog[open]"
    find("#game-room-inventory dialog[open]").send_keys(:escape)
    assert_selector "#game-room-inventory button[data-item-handover-name-param=Corde]"
    assert_selector "#game-room-inventory", text: "Corde"
    assert_selector "#game-room-inventory button[data-action='details-dialog#open']", text: "Potion"
  end

  test "a sheet changed from the window of the room comes back in « Ma fiche », the room and its tab left as they are" do
    open_room_as("joueur")
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    page.execute_script("document.body.dataset.beforeChange = 'yes'")
    find("#game-room-player-turn-card a[data-panel-id=game-room-panel-character]").click
    within("#game-room-panel-character[data-open]") { click_on "Modifier ma fiche" }
    within("#character-sheet-dialog[open]") do
      fill_in "character[name]", with: "Aria la Brave"
      click_on "Enregistrer"
    end

    assert_no_selector "#character-sheet-dialog[open]"
    assert_selector "body[data-before-change] #game-room-panel-character[data-open] h2", text: "Aria la Brave"

    # The tabs sent again by morphing keep the tab shown
    within("#game-room-panel-character[data-open]") { find("[role=tab]", text: "Inventaire").click }
    @character.update!(name: "Aria l'Ancienne")
    page.execute_script("Turbo.renderStreamMessage(arguments[0])", sheet_sent_again)
    assert_selector "#game-room-panel-character h2", text: "Aria l'Ancienne"
    assert_selector "#game-room-panel-character [role=tab][aria-selected=true]", text: "Inventaire"
    assert_selector "#game-room-panel-inventory", visible: true
    assert_selector "#game-room-panel-character-sheet", visible: :hidden
  end

  private

  def sheet_sent_again
    game_room = GameRoom.new(@character.reload.participation)
    content = I18n.with_locale(:fr) do
      ApplicationController.render(partial: "game_rooms/sheet_window_content", locals: { game_room: },
                                   assigns: { game_room: })
    end
    %(<turbo-stream action="update" method="morph" target="game-room-panel-character-box">) +
      %(<template>#{content}</template></turbo-stream>)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end

  # From the square « Ma fiche » of the card at the bottom, then its tab
  def open_inventory
    find("#game-room-player-turn-card a[data-panel-id=game-room-panel-character]").click
    within("#game-room-panel-character[data-open]") { find("[role=tab]", text: "Inventaire").click }
  end

  def open_room_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
  end
end
