require "application_system_test_case"

# The game master's card while the turns run, and the window of the actions of a fighter above it (mockup
# turn-bottom.html): the card of the creature that plays opens by itself; once the player who plays leaves the reach
# of creatures, a small gold card opens above his own, whose « Attaquer » opens the creature on its window
# « Attaquer », the player aimed (ReactionOffers::CreatureReachLeft). « Tour suivant » passes the turn, the portraits keeping their place; « Fin du
# tour par tour » ends the turns
class GameMasterTurnCardTest < ApplicationSystemTestCase
  # Sent live, in the language of the template of the test
  MAKE_REACT = "##{ReactionPromptsHelper::MAKE_REACT_ID} dialog[open] button[data-spec=make-react]".freeze
  REACTION_CARD = "##{ReactionPromptsHelper::MAKE_REACT_ID} dialog".freeze
  ATTACKS = [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants", "reach" => 1.5 }].freeze

  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    snapshot = sheet_template.snapshot.merge(
      "npc_fields" => { "fields" => [{ "key" => "attacks", "label" => "Attaques", "type" => "attacks" }] }
    )
    snapshot["character_fields"] = snapshot["character_fields"].merge("grid" => { "cell_length" => 1.5, "unit" => "m" })
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", sheet: { "attacks" => ATTACKS })
    @aria_token = tavern.board_tokens.create!(character: aria, column: 2, row: 2, hidden: false)
    @goblin_token = tavern.board_tokens.create!(character: goblin, column: 3, row: 3, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: false).call
    TurnByTurns::Ready.new(@game_table.reload).call
  end

  test "Aria walks out of the goblin's reach: the gold card opens; « Attaquer » opens the goblin, Aria aimed" do
    open_room_as_game_master
    assert_no_selector REACTION_CARD, visible: :all

    walk_aria_to(2, 6)
    assert_no_selector "dialog:modal"
    find(MAKE_REACT).click

    # Its window « Attaquer » alone, not its card, which would stay open out of its turn
    within("dialog#turn-attack-dialog[open]") do
      assert_selector "input[name=opportunity]", visible: :all
      assert_selector "input[name=target][value='#{@aria_token.id}']:checked", visible: :all
      assert_selector "button[name=part]:not([disabled])", text: "Toucher"
    end
    assert_no_selector "##{ActionWindowsHelper::DIALOG_ID}[open]"
    # Out of the way while the game master attacks, back once he closes « Attaquer » without striking
    assert_no_selector "#{REACTION_CARD}[open]"
    find("dialog#turn-attack-dialog[open]").send_keys(:escape)
    assert_no_selector "dialog#turn-attack-dialog[open]"
    assert_selector "#{REACTION_CARD}[open]"
  end

  test "a token moved while « Attaquer » is open: its reach is worked out again" do
    open_room_as_game_master
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    within("##{ActionWindowsHelper::DIALOG_ID}[open]") { click_on "Attaquer" }
    assert_selector "dialog#turn-attack-dialog[open] input[name=target][value='#{@aria_token.id}']", visible: :all

    @aria_token.update!(column: 9, row: 9)
    BoardTokensSender.new(@game_table).send_game_master_tokens

    assert_no_selector "dialog#turn-attack-dialog[open] input[name=target][value='#{@aria_token.id}']", visible: :all
  end

  test "the portrait of a creature opens its window on « En jeu »; Escape closes it, and only it" do
    open_room_as_game_master

    find("button[data-combat-strip-target=portrait][aria-label*=Gobelin]").click
    assert_selector "dialog#npc-dialog[open] #npc-dialog-title", text: "Gobelin"
    assert_selector "#npc-window-tab-in_play[aria-selected=true]"

    find("dialog#npc-dialog").send_keys(:escape)
    assert_no_selector "dialog#npc-dialog[open]"
    # The Escape that closed it never reached the room, which would have asked to leave the game
    assert_no_selector "dialog[open]"
  end

  test "of two creatures left behind, the card offers each; « Ignorer » lets them both go" do
    add_a_second_goblin
    open_room_as_game_master
    walk_aria_to(2, 6)
    assert_selector MAKE_REACT, count: 2
    find(MAKE_REACT, text: /Gobelin archer/).click
    assert_selector "dialog#turn-attack-dialog[open]", text: /Gobelin archer/
    find("dialog#turn-attack-dialog[open]").send_keys(:escape)

    within("#{REACTION_CARD}[open]") { find("form[action$='creature_reactions'] button").click }

    assert_no_selector REACTION_CARD, visible: :all
    lines = @game_table.chat_messages.where(event_key: ReactionOffers::CreatureReachLeft::EVENT_KEY)
    assert_equal([ReactionOffers::IGNORED] * 2, lines.map { |line| line.event_params["reaction"] })
  end

  test "the card of the creature that plays opens by itself and follows the turn; « Fin du tour par tour » ends the turns" do
    open_room_as_game_master
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Gobelin/
    assert_no_selector MAKE_REACT

    # Closed, it stays so; its portrait in the order opens it again
    find("##{ActionWindowsHelper::DIALOG_ID}").send_keys(:escape)
    assert_no_selector "##{ActionWindowsHelper::DIALOG_ID}[open]"
    find("button[data-combat-strip-target=portrait][data-fighter-name=Gobelin]").click
    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Gobelin/

    # Aria plays again: the window of the creature that played closes
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_no_selector "##{ActionWindowsHelper::DIALOG_ID}[open]"
    assert_selector "button[data-combat-strip-target=portrait][data-fighter-name=Aria][data-current]"

    # The turns end while the card of the creature is open: it closes with them
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_selector "##{ActionWindowsHelper::DIALOG_ID}[open] h2", text: /Gobelin/
    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Fin du tour par tour" }
    within("#confirm-dialog[open]") { click_on "Fin du tour par tour" }
    assert_no_selector "##{ActionWindowsHelper::DOCK_ID}"
    assert_no_selector "##{ActionWindowsHelper::DIALOG_ID}[open]"
    assert_nil @game_table.reload.turn_by_turn
  end

  # The tab that passes the turn gets the same strip in its answer and in its stream: the second one changes nothing
  test "the same strip sent again leaves the page as it is" do
    open_room_as_game_master
    mark_the_strip
    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    assert_no_selector "#game-room-combat-strip[data-marked]"
    mark_the_strip

    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    sleep 0.5

    assert_selector "#game-room-combat-strip[data-marked=yes]"
  end

  # The round is in the dock (decision of Anthony, 8 December): the portraits of the game master keep their place, the
  # one who plays only lifted
  test "when the turn passes, neither the card nor the portraits move; the portrait lifted changes" do
    open_room_as_game_master
    note_the_animations

    within("##{ActionWindowsHelper::DOCK_ID}") { click_on "Tour suivant" }
    assert_no_selector MAKE_REACT

    assert_empty page.evaluate_script("window.animatedElements")
    assert_selector "button[data-combat-strip-target=portrait][data-fighter-name=Gobelin][data-current]"
    assert_no_selector "button[data-combat-strip-target=portrait][data-fighter-name=Aria][data-current]"
  end

  private

  # Her walk on her turn, as the server takes it (GameTables::BoardTokens::MovesController): the lines of the
  # creatures she leaves behind, the card of the game master sent to the page
  def walk_aria_to(column, row)
    wait_for_controller("[data-controller~=act-window]", "act-window")
    walk = @aria_token.reload.walk_as_a_player(column, row)
    ReactionOffers::CreatureReachLeft.new(@aria_token, walk).call
    assert_selector MAKE_REACT
  end

  # Behind Aria, out of the order of the turns
  def add_a_second_goblin
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin archer", sheet: { "attacks" => ATTACKS })
    @goblin_token.game_map.board_tokens.create!(character: goblin, column: 1, row: 1, hidden: false)
  end

  # Every element given an animation: by its id, a place of the strip by the name of its fighter
  def note_the_animations
    page.execute_script(<<~JS)
      window.animatedElements = []
      const animate = Element.prototype.animate
      Element.prototype.animate = function (...options) {
        const portrait = this.querySelector?.("[data-combat-strip-target=portrait]")
        window.animatedElements.push(portrait ? `place of ${portrait.dataset.fighterName}` : this.id)
        return animate.apply(this, options)
      }
    JS
  end

  # A mark on the strip in the page: gone once the server's strip has replaced it
  def mark_the_strip
    page.execute_script("document.getElementById('game-room-combat-strip').dataset.marked = 'yes'")
  end

  def open_room_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    wait_for_controller("#game-room-combat-strip", "combat-strip")
  end
end
