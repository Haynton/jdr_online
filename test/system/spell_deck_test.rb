require "application_system_test_case"

# The deck of spells of a player out of a fight, in the browser (spell_deck_controller.js): « Sorts » of the card opens
# it on the cantrips, a tab of the band shows the cards of its level, a card chosen opens big and the band offers the
# levels that pay it, « Utiliser » writes the line in the feed and closes the deck; Escape closes the big card, then
# the deck, without asking to leave the game. On the turn, the big card of a spell pointed at in the hand or in
# « Grimoire », which casts it
class SpellDeckTest < ApplicationSystemTestCase
  include TurnAttackBoard

  TURN_ACTIONS = [{ "key" => "action", "label" => "Action" },
                  { "key" => "bonus_action", "label" => "Action bonus" }].freeze
  SPELL_CASTING = { "casting_time_from" => "casting_time", "concentration_from" => "concentration",
                    "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" },
                                        { "casting_time" => "Action bonus", "turn_action" => "bonus_action" }] }.freeze
  # [key, name, level, casting time, concentration]
  SPELLS = [["fire-bolt", "Trait de feu", 0, "Action", false],
            ["magic-missile", "Projectile magique", 1, "Action", false],
            ["bless", "Bénédiction", 1, "Action", true],
            ["misty-step", "Foulée brumeuse", 2, "Action bonus", false]].freeze

  setup do
    build_the_table
    declare_the_spell_casting
    visit new_user_session_path
    fill_in "user_email", with: "joueur@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-story-card [data-controller~=spell-deck]", "spell-deck")
  end

  test "a card chosen opens big, the band offers the levels that pay it, and « Utiliser » spends the one chosen" do
    find("button[aria-controls=game-room-spell-deck]").click
    assert_selector "button[data-key=fire-bolt]"
    assert_no_selector "button[data-key=misty-step]"
    find("label[title='Niveau 2 : 2 sur 2']").click
    find("button[data-key=misty-step]").click

    assert_selector "#spell-deck-card-misty-step"
    assert_selector "div[data-spell-deck-target=fan]", visible: :hidden
    assert_selector "input[name=slot][data-level='1']:disabled", visible: :all
    assert_selector "input[name=slot][data-level='2']:checked", visible: :all
    assert_selector "#spell-deck-card-misty-step label[data-chosen]", text: "Niv. 2"

    within("#spell-deck-card-misty-step") { click_on "Utiliser" }

    assert_selector "aside[aria-labelledby=game-room-chat-title]", text: "Grom lance Foulée brumeuse (niveau 2)"
    assert_selector "#game-room-spell-deck", visible: :hidden
    assert_equal({ "2" => 1 }, @grom_token.character.reload.spell_slots_used)
  end

  test "Escape closes the big card, then the deck, and only then asks to leave" do
    opener = find("button[aria-controls=game-room-spell-deck]")
    opener.click
    find("label[title='Niveau 1 : 4 sur 4']").click
    find("button[data-key=bless]").click
    assert_selector "#spell-deck-card-bless"

    find("#spell-deck-card-bless").send_keys(:escape)
    assert_no_selector "#spell-deck-card-bless"
    assert_selector "button[data-key=bless]"

    opener.send_keys(:escape)
    assert_selector "#game-room-spell-deck", visible: :hidden
    assert_no_selector "#confirm-dialog[open]"

    opener.send_keys(:escape)
    assert_selector "#confirm-dialog[open]"
  end

  test "on the turn, « Sorts » opens the deck too, and « Lancer » spends the action of the turn" do
    start_the_turns
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-player-turn-card [data-controller~=spell-deck]", "spell-deck")

    find("#game-room-player-turn-card button[aria-controls=game-room-spell-deck]").click
    find("button[data-key=fire-bolt]").click
    within("#spell-deck-card-fire-bolt") { click_on "Lancer" }

    assert_selector "aside[aria-labelledby=game-room-chat-title]", text: "Grom lance Trait de feu"
    assert_equal ["action"], @grom_token.reload.turn_actions_spent
  end

  test "on the turn, « Grimoire » lists every spell: one taken out of the hand leaves it, a spell is cast from the list" do
    start_the_turns
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-player-turn-card [data-controller~=spell-deck]", "spell-deck")

    find("#game-room-player-turn-card button[aria-controls=game-room-spell-deck]").click
    find("button[aria-controls=game-room-spell-grimoire]").click
    find("#game-room-spell-grimoire button[aria-label='Retirer Foulée brumeuse de ma main']").click

    assert_selector "#game-room-spell-grimoire button[aria-label='Mettre Foulée brumeuse dans ma main'][aria-pressed=false]"
    assert_no_selector "#game-room-spell-hand button[data-key=misty-step]", visible: :all
    assert_selector "#game-room-spell-hand", visible: :hidden
    assert_not_includes @grom_token.character.reload.play_preferences["hand"], "misty-step"

    find("#game-room-spell-grimoire button[data-key=misty-step]").click
    assert_selector "#spell-deck-card-misty-step"
    assert_selector "#game-room-spell-grimoire"
    within("#spell-deck-card-misty-step") { click_on "Lancer" }

    assert_selector "aside[aria-labelledby=game-room-chat-title]", text: "Grom lance Foulée brumeuse"
  end

  test "on the turn, the big card of a card of the hand pointed at, above it within the screen, stays and casts" do
    start_the_turns
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-player-turn-card [data-controller~=spell-deck]", "spell-deck")

    find("#game-room-player-turn-card button[aria-controls=game-room-spell-deck]").click
    find("#game-room-spell-hand button[data-key=bless]").hover
    big_card = find("#spell-deck-card-bless")
    assert_centred_over find("#game-room-spell-hand button[data-key=bless]"), big_card
    big_card.hover
    page.save_screenshot(ENV["SHOT_HAND"]) if ENV["SHOT_HAND"]
    within(big_card) { click_on "Lancer" }

    assert_selector "aside[aria-labelledby=game-room-chat-title]", text: "Grom lance Bénédiction"
  end

  test "on the turn, « Grimoire » shows beside it the big card of the line pointed at, as high as it" do
    start_the_turns
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-player-turn-card [data-controller~=spell-deck]", "spell-deck")

    find("#game-room-player-turn-card button[aria-controls=game-room-spell-deck]").click
    find("button[aria-controls=game-room-spell-grimoire]").click
    assert_selector "#spell-deck-card-fire-bolt"
    find("#game-room-spell-grimoire button[data-key=misty-step]").hover
    assert_selector "#spell-deck-card-misty-step"
    assert_selector "#game-room-spell-grimoire button[data-key=misty-step][data-shown]"
    page.save_screenshot(ENV["SHOT_GRIMOIRE"]) if ENV["SHOT_GRIMOIRE"]

    grimoire = box_of("#game-room-spell-grimoire")
    big_card = box_of("#spell-deck-card-misty-step")
    assert_equal [grimoire["top"], grimoire["height"]], [big_card["top"], big_card["height"]]
    assert_in_delta 2.0 / 3, big_card["width"].fdiv(big_card["height"]), 0.01
  end

  test "on the turn, « Grimoire » moved by its head takes its big card along beside it" do
    start_the_turns
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-player-turn-card [data-controller~=spell-deck]", "spell-deck")
    find("#game-room-player-turn-card button[aria-controls=game-room-spell-deck]").click
    find("button[aria-controls=game-room-spell-grimoire]").click
    assert_selector "#spell-deck-card-fire-bolt"

    head = find("#game-room-spell-grimoire [data-window-drag-target=handle] h2")
    page.driver.browser.action.click_and_hold(head.native).move_by(-150, 60).release.perform
    assert_selector "#game-room-spell-grimoire[data-moved-to]"

    grimoire = evaluate_script("document.querySelector('#game-room-spell-grimoire').getBoundingClientRect().toJSON()")
    big_card = evaluate_script("(element => ({ left: parseFloat(element.style.left), top: parseFloat(element.style.top) }))" \
                               "(document.querySelector('#spell-deck-card-fire-bolt'))")
    assert_in_delta grimoire["right"] + 16, big_card["left"], 1
    assert_in_delta grimoire["top"], big_card["top"], 1
  end

  test "on the turn of a player, the game master reads their deck from the card of the turn, nothing to cast" do
    start_the_turns
    Capybara.reset_session!
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("[data-controller~=act-window]", "act-window")
    wait_for_controller("#game-room-turn-card [data-controller~=spell-deck]", "spell-deck")

    click_on "Agir"
    playing_key = find("[data-controller~=act-window]")["data-act-window-playing-key-value"]
    find("button[data-combat-strip-target=portrait][data-group-key='#{playing_key}']").click
    find("#game-room-turn-card button[aria-controls=game-room-spell-deck]").click
    find("label[title='Niveau 2 : 2 sur 2']").click
    find("button[data-key=misty-step]").click

    assert_selector "#spell-deck-card-misty-step", text: "Foulée brumeuse"
    assert_no_selector "#spell-deck-card-misty-step button[name=spell]"
  end

  private

  # Where the page placed it (style), not where the animation that grows it shows it now
  def box_of(selector)
    evaluate_script("(element => ({ top: parseFloat(element.style.top) || element.getBoundingClientRect().top, " \
                    "height: element.offsetHeight, width: element.offsetWidth }))(document.querySelector('#{selector}'))")
  end

  def assert_centred_over(card, big_card)
    card_middle = evaluate_script("(box => box.left + box.width / 2)(arguments[0].getBoundingClientRect())", card)
    big_card_box = evaluate_script("(element => ({ middle: parseFloat(element.style.left) + element.offsetWidth / 2, " \
                                   "top: parseFloat(element.style.top), bottom: parseFloat(element.style.top) + " \
                                   "element.offsetHeight }))(arguments[0])", big_card)
    assert_in_delta card_middle, big_card_box["middle"], 1
    assert_operator big_card_box["top"], :>=, 8
    assert_operator big_card_box["bottom"], :<=, evaluate_script("window.innerHeight")
  end

  # Grom is a mage of level 3 (4 slots of level 1, 2 of level 2) who knows the spells above, always prepared
  def declare_the_spell_casting
    character_fields = CHARACTER_FIELDS.merge(EquipmentSpellsTemplateBuilder.character_fields)
                                       .merge("fields" => CHARACTER_FIELDS["fields"] + spellcaster_fields,
                                              "turn_actions" => TURN_ACTIONS,
                                              "spell_casting" => SPELL_CASTING)
                                       .except("creation_steps")
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => character_fields))
    @grom_token.character.update!(sheet: @grom_token.character.sheet.merge("class" => "Mage", "level" => 3),
                                  spells: known_spells)
  end

  def spellcaster_fields
    EquipmentSpellsTemplateBuilder.fields.select { |field| %w[class level].include?(field["key"]) }
  end

  def known_spells
    SPELLS.map do |key, name, level, casting_time, concentration|
      { "key" => key, "name" => name, "level" => level, "always_prepared" => true,
        "properties" => { "level" => level, "casting_time" => casting_time, "concentration" => concentration } }
    end
  end
end
