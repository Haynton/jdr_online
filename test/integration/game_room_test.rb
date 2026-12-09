require "test_helper"
require "turbo/broadcastable/test_helper"

# The game room of a table: a board on the whole screen with its islands instead of the navigation of the app, the
# tools of its bar in groups and by role, the party, and the sheet of a character in its window (any player's for the
# game master, their own for a player)
class GameRoomTest < ActionDispatch::IntegrationTest
  SHEET_FRAME_HEADERS = { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }.freeze

  include Turbo::Broadcastable::TestHelper
  include LivekitEnvironment

  GAME_MASTER_TOOLS = ["Cartes", "Éditeur de carte", "Personnages", "Objets", "Jukebox", "Dés"].freeze
  # The fields of the game the template declares, as the heroic fantasy: hit points, temporary ones, inspiration
  VITAL_FIELDS = [
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
      "on_rest" => "reset_to_max", "at_creation" => false, "section" => "Notes" },
    { "key" => "temp_hp", "label" => "PV temporaires", "type" => "resource", "absorbs_damage_for" => "hp",
      "at_creation" => false, "section" => "Notes" },
    { "key" => "inspiration", "label" => "Inspiration", "type" => "boolean", "at_creation" => false, "section" => "Notes" },
    { "key" => "armor_class_bonus", "label" => "Bonus de CA", "type" => "number", "at_creation" => false,
      "game_master_adjusts" => true, "min" => -10, "max" => 10, "section" => "Notes" },
    { "key" => "armor_class", "label" => "Classe d'armure", "type" => "computed", "rule" => "worn_armor_class",
      "based_on" => "intelligence", "bonus_from" => "armor_class_bonus", "section" => "Notes",
      "game_room" => %w[defense] },
    { "key" => "silver", "label" => "Pièces d'argent", "abbreviation" => "pa", "type" => "number", "min" => 0,
      "max" => 100, "at_creation" => false, "currency" => true, "section" => "Notes" }
  ].freeze
  DEATH_SAVE_FIELDS = [
    { "key" => "death_successes", "label" => "Réussites", "type" => "number", "at_creation" => false,
      "internal" => true, "section" => "Notes" },
    { "key" => "death_failures", "label" => "Échecs", "type" => "number", "at_creation" => false, "internal" => true,
      "section" => "Notes" }
  ].freeze
  DEATH_SAVES = { "label" => "Jets contre la mort", "sides" => 20, "success_from" => 10, "needed" => 3,
                  "successes_from" => "death_successes", "failures_from" => "death_failures" }.freeze
  RESOURCE = { "key" => "arcane_recovery", "label" => "Restauration arcanique", "uses" => [1] * 20,
               "recovery" => "long_rest" }.freeze
  # The details are a tab of « Ma fiche » (GameRoomTools::SHEET_TABS)
  PLAYER_TOOLS = ["Ma fiche", "Dés"].freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @other_player = create_user("autre")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template(extra_fields: VITAL_FIELDS)
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @character = create_character(@player, "Aria")
    @other_character = create_character(@other_player, "Borin")
    @game_table.characters.create!(kind: :monster, name: "Gobelin", visible_to_players: false)
  end

  test "the game master gets the tools of the game master in groups, not the navigation of the app" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "#side-nav", count: 0
    assert_select "h1", text: "La Crypte"
    assert_equal GAME_MASTER_TOOLS, tool_names
    assert_equal %w[Carte Biblio. Dés], css_select("nav [role=group] > span[id^=game-room-tool-group]").map(&:text)
    assert_select "#game-room-panel-npcs", text: /Gobelin/
  end

  test "the game master reads the price lists of the template, a player never" do
    lists = [{ "key" => "inn", "label" => "Auberge (une nuit)",
               "lines" => [{ "label" => "Modeste", "price" => "5 pa", "note" => "Un lit propre" }] }]
    @game_table.sheet_template.update!(character_fields: @game_table.sheet_template.character_fields
                                                          .merge("price_lists" => lists))
    sign_in @game_master
    get game_table_path(@game_table)
    # In « Référence », with the rules when the template has some (decision of 5 December)
    assert_equal GAME_MASTER_TOOLS.dup.insert(4, "Référence"), tool_names
    open_room_panel(@game_table, "reference")
    assert_select "#game-room-panel-reference-content", text: /Auberge \(une nuit\).*Modeste.*5 pa.*Un lit propre/m

    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-panel-reference", count: 0
    assert_select "dt", text: "Modeste", count: 0
  end

  test "the strip of the fighters shows the players out of the turns, the game master may start them" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "[data-controller~=combat-strip]" do
      assert_select "li[data-side=player]", count: 2
      assert_select "button[data-combat-strip-target=portrait][aria-label^=?]", "Aria"
      assert_select "form[action='#{game_table_turn_by_turn_path(@game_table)}'] button[data-start-turns]", text: /Lancer le tour par tour/
      assert_select "form[action='#{game_table_turn_by_turn_path(@game_table)}'] input[name=with_initiative][value=true]"
      assert_select "form[action='#{game_table_turn_by_turn_path(@game_table)}'][data-turbo-confirm]", count: 0
      assert_select "dialog form[action='#{game_table_turn_by_turn_path(@game_table)}']", count: 0
      assert_select "ol[data-action*='combat-strip#pointerDown']"
      # Out of the turns, a player's portrait opens their window, no quick sheet (decision of Anthony, 5 December)
      assert_select "section[data-combat-strip-target=sheet]", count: 0
      assert_select "button[data-combat-strip-target=portrait][data-window-url=?][data-window-frame=?]",
                    game_table_character_sheet_path(@game_table, @character), GameRoomHelper::SHEET_FRAME
    end
  end

  test "the strip shows a picture when the character has one, else its initials like its token on the board" do
    @other_character.avatar.attach(io: file_fixture("map.png").open, filename: "map.png", content_type: "image/png")
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "[data-controller~=combat-strip]" do
      assert_select "[data-group-key='character-#{@character.id}'] span[aria-hidden=true]", text: "AR"
      assert_select "[data-group-key='character-#{@other_character.id}'] img"
    end
  end

  test "a player's portrait carries no letter badge, only a creature's does" do
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    tavern.board_tokens.create!(character: @character, column: 1, row: 1, hidden: false)
    goblin_sheet = @game_table.characters.find_by(name: "Gobelin")
    goblin = tavern.board_tokens.create!(character: goblin_sheet, column: 2, row: 1)
    tavern.board_tokens.create!(character: creature_like(goblin_sheet), column: 3, row: 1)
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "[data-group-key='character-#{@character.id}'] span[class*='-right-1.5']", count: 0
    assert_select "[data-group-key='token-#{goblin.id}'] span[class*='-right-1.5']", text: "A"
  end

  test "out of the turns, the game master sees every creature of the board, the hidden one with a crossed eye" do
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    tavern.board_tokens.create!(character: wolf, column: 1, row: 1, hidden: false)
    tavern.board_tokens.create!(character: creature_like(wolf), column: 2, row: 1, hidden: true)

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "li[data-side=enemy]:not([hidden])", count: 2
    assert_select "li[data-side=enemy] [data-hidden-mark]", count: 1

    sign_in @player
    get game_table_path(@game_table)
    assert_select "li[data-side=enemy]", count: 0
  end

  test "the initiatives show to the game master alone while the order is set, to nobody once the turns run" do
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    tavern.board_tokens.create!(character: @character, column: 1, row: 1, hidden: false, initiative: 17,
                                turn_position: 0)
    turn_by_turn = @game_table.create_turn_by_turn!(with_initiative: true)

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "[data-initiative-mark]", text: "17"

    sign_in @player
    get game_table_path(@game_table)
    assert_select "[data-initiative-mark]", count: 0

    turn_by_turn.running!
    get game_table_path(@game_table)
    assert_select "[data-initiative-mark]", count: 0

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "[data-initiative-mark]", count: 0
  end

  test "in the narration a player sees their card, whose picture opens their panel, no quick sheet, no turns" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-combat-strip" do
      assert_select "##{PlayerTurnCardsHelper::CARD_ID} button[data-panel-id=game-room-panel-character]" \
                    "[data-action='game-room-panels#toggle'][aria-controls=game-room-panel-character]", count: 1
      assert_select "section[data-combat-strip-target=sheet]", count: 0
      assert_select "button[data-start-turns]", count: 0
    end
  end

  test "a player has their inventory, and their spells only when they have some" do
    @character.inventory_items.create!(key: "dagger", name: "Dague", quantity: 2, description: "Une lame courte.")
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-panel-inventory", text: /2 × Dague/
    assert_select "#game-room-panel-spells", count: 0
    assert_select "[data-controller~=details-dialog] dialog#details-dialog", count: 1

    @character.update_columns(spells: [{ "key" => "fire-bolt", "name" => "Trait de feu", "level" => 0,
                                         "properties" => { "school" => "Évocation", "casting_time" => "Action",
                                                           "concentration" => true } }])
    sign_in @player
    get game_table_path(@game_table)

    assert_includes tool_names, "Sorts"
    assert_select "#game-room-panel-spells button[data-action='spell-card-dialog#open']", text: /Trait de feu/ do
      assert_select "span", text: "Action"
      assert_select "span", text: "Concentration"
    end
    assert_select "#game-room-panel-spells template[data-spell-card-big]", text: /Évocation · Sort mineur/
  end

  test "a player has their features, a tab of « Ma fiche », only when their options name some" do
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-panel-features", count: 0

    give_the_mage_a_feature
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-panel-character [role=tab]", text: "Capacités"
    assert_select "#game-room-panel-features", text: /Classe · Mage/ do
      assert_select "details[name] summary", text: /Restauration arcanique/
      assert_select "details[name] p", text: "Regagne des emplacements."
    end
  end

  test "the summary sheet of a character lists its features" do
    give_the_mage_a_feature
    sign_in @player
    get character_path(@character)

    assert_select "#summary_features", text: "Capacités"
    assert_select "button[data-details-dialog-name-param=?]", "Restauration arcanique"
  end

  test "a player takes their items away one by one, the last one asked first, and the panel is redrawn" do
    dagger = @character.inventory_items.create!(key: "dagger", name: "Dague", quantity: 2)
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-inventory form[action=?]:not([data-turbo-confirm])",
                  game_table_inventory_item_path(@game_table, dagger)

    delete game_table_inventory_item_path(@game_table, dagger), as: :turbo_stream

    assert_equal 1, dagger.reload.quantity
    assert_select "turbo-stream[action=replace][target=game-room-inventory]"
    assert_select "#game-room-inventory form[data-turbo-confirm^=?]", "Retirer « Dague » de l'inventaire ?"

    delete game_table_inventory_item_path(@game_table, dagger), as: :turbo_stream

    assert_not InventoryItem.exists?(dagger.id)
  end

  test "a player takes a whole item away by its bin, asked first, never one more" do
    arrows = @character.inventory_items.create!(key: "arrows", name: "Flèches", quantity: 20)
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-inventory form[data-turbo-confirm=?] input[name=whole]",
                  "Retirer « Flèches » de l'inventaire ? Les 20 exemplaires partent."

    delete game_table_inventory_item_path(@game_table, arrows), params: { whole: 1 }, as: :turbo_stream

    assert_not InventoryItem.exists?(arrows.id)
    assert_select "turbo-stream[action=replace][target=game-room-inventory]"
  end

  test "a player equips an armour, a shield or a weapon, one armour at a time, and the panel is redrawn" do
    leather = @character.inventory_items.create!(key: "leather-armor", name: "Armure de cuir", equipped: true,
                                                 properties: { "armor_base" => 11 })
    chain_mail = @character.inventory_items.create!(key: "chain-mail", name: "Cotte de mailles",
                                                    properties: { "armor_base" => 16, "armor_dexterity_cap" => 0 })
    rope = @character.inventory_items.create!(key: "rope", name: "Corde")
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-inventory input[role=switch][aria-label=?]:not([checked])", "Équiper « Cotte de mailles »"
    assert_select "#game-room-inventory input[role=switch][aria-label=?]", "Équiper « Corde »", count: 0

    @character.update_columns(sheet: @character.sheet.merge("intelligence" => 14))
    assert_turbo_stream_broadcasts @game_table do
      patch game_table_inventory_item_path(@game_table, chain_mail), params: { equipped: "1" }, as: :turbo_stream
    end

    assert_select "turbo-stream[action=replace][target=game-room-inventory]"
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-armor-class", text: "16"
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-attacks"
    assert chain_mail.reload.equipped
    assert_not leather.reload.equipped

    patch game_table_inventory_item_path(@game_table, rope), params: { equipped: "1" }, as: :turbo_stream
    assert_response :not_found
    assert_not rope.reload.equipped
  end

  test "nobody equips an item of someone else's character, the game master neither" do
    sword = @other_character.inventory_items.create!(key: "longsword", name: "Épée longue",
                                                     properties: { "damage_dice" => "1d8" })

    [@player, @game_master].each do |user|
      sign_in user
      patch game_table_inventory_item_path(@game_table, sword), params: { equipped: "1" }, as: :turbo_stream

      assert_response :not_found
    end
    assert_not sword.reload.equipped
  end

  test "a player takes coins out of their purse, never below 0, and never adds any" do
    @character.update!(sheet: @character.sheet.merge("silver" => 8))
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-inventory form[action=?] input[type=radio][name=coin][value=silver]",
                  game_table_purse_path(@game_table)
    assert_select "#character-#{@character.id}-purse dd", text: "8"
    assert_select "#game-room-inventory button[value=add]", count: 0

    # The purse goes to the table too: the window of the game master shows it
    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      assert_queries_match(/FOR UPDATE/) do
        patch game_table_purse_path(@game_table), params: { coin: "silver", amount: 3 }, as: :turbo_stream
      end
    end
    assert_equal 5, @character.reload.sheet["silver"]
    assert_select "turbo-stream[action=replace][target=game-room-inventory]"
    assert(broadcasts.any? { |element| element["targets"] == "#character-#{@character.id}-purse" })

    patch game_table_purse_path(@game_table), params: { coin: "silver", amount: 9 }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_select "#game-room-purse-error", text: "Il n'y a que 5 pa dans la bourse."

    patch game_table_purse_path(@game_table), params: { coin: "silver", amount: 2, direction: "add" }, as: :turbo_stream
    assert_equal 3, @character.reload.sheet["silver"]
  end

  test "the game master sees the purse of a player in the window of their character" do
    @character.update!(sheet: @character.sheet.merge("silver" => 15))
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character), headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }

    assert_select "#character-#{@character.id}-purse div[title=?] dd", "Pièces d'argent", text: "15"
    assert_select "#character-#{@character.id}-purse ~ form", count: 0
  end

  test "nobody fills the purse of a coin the template does not declare, nor the game master their own" do
    sign_in @player
    patch game_table_purse_path(@game_table), params: { coin: "hp", amount: 8, direction: "add" }, as: :turbo_stream
    assert_response :not_found

    sign_in @game_master
    patch game_table_purse_path(@game_table), params: { coin: "silver", amount: 8, direction: "add" }, as: :turbo_stream
    assert_response :not_found
  end

  test "the game master gives money to a player, written in the chat; a player never does" do
    sign_in @game_master
    open_room_panel(@game_table, "items")
    assert_select "dialog form[action=?] select[name=coin]", game_table_money_gift_path(@game_table)

    broadcasts = capture_turbo_stream_broadcasts([@game_table, @character.participation]) do
      post game_table_money_gift_path(@game_table),
           params: { character_ids: [@character.id], coin: "silver", amount: 12 }, as: :turbo_stream
    end

    # Said in a bubble, the room of the game master left as it is; the purse of the player sent again, no reload
    assert_response :ok
    assert_select "turbo-stream[action=append][targets=body] template [role=status]"
    assert_equal 12, @character.reload.sheet["silver"]
    assert_equal({ "count" => 12, "coin" => "pa", "character" => "Aria" }, ChatMessage.last.event_params)
    assert_equal([["replace", PlayerTurnCardsHelper::CARD_ID], ["replace", InventorySender::INVENTORY_ID]],
                 broadcasts.map { |element| [element["action"], element["target"]] })

    # Read under a lock: two gifts at once never start from the same purse
    assert_queries_match(/FOR UPDATE/) do
      post game_table_money_gift_path(@game_table), params: { character_ids: [@character.id], coin: "silver", amount: 1 }
    end
    assert_redirected_to game_table_path(@game_table)

    sign_in @player
    post game_table_money_gift_path(@game_table), params: { character_ids: [@character.id], coin: "silver", amount: 12 }
    assert_response :not_found
    assert_equal 13, @character.reload.sheet["silver"]
  end

  test "the game master gives money to several players at once, or to none when one purse would overflow" do
    @other_character.update_columns(sheet: @other_character.sheet.merge("silver" => CharacterMoney::MONEY_LIMIT))
    sign_in @game_master

    post game_table_money_gift_path(@game_table),
         params: { character_ids: [@character.id, @other_character.id], coin: "silver", amount: 5 }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal 0, @character.reload.sheet["silver"].to_i

    @other_character.update_columns(sheet: @other_character.sheet.merge("silver" => 0))
    post game_table_money_gift_path(@game_table),
         params: { character_ids: [@character.id, @other_character.id], coin: "silver", amount: 5 }, as: :turbo_stream
    assert_select "template [role=status]", text: /5 pa donnés à chacun : Aria et Borin./
    assert_equal [5, 5], [@character, @other_character].map { |character| character.reload.sheet["silver"] }
  end

  test "a player spends gold pieces, never more than they have" do
    @character.update_columns(sheet: @character.sheet.merge("gold" => 7))
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-inventory form[action=?] input[name=amount][max='7']",
                  game_table_inventory_value_path(@game_table, "gold")

    patch game_table_inventory_value_path(@game_table, "gold"), params: { amount: 5 }, as: :turbo_stream

    assert_equal 2, @character.reload.sheet["gold"]
    assert_select "turbo-stream[action=replace][target=game-room-inventory]"

    assert_queries_match(/FOR UPDATE/) do
      patch game_table_inventory_value_path(@game_table, "gold"), params: { amount: 3 }, as: :turbo_stream
    end

    assert_response :unprocessable_content
    assert_select "#inventory-value-gold-error", text: "Indiquez une somme de 1 à 2."
    assert_equal 2, @character.reload.sheet["gold"]
  end

  test "nobody spends the gold of someone else's character, nor a value that is not kept with the inventory" do
    @other_character.update_columns(sheet: @other_character.sheet.merge("gold" => 7))
    sign_in @player
    patch game_table_inventory_value_path(@game_table, "level"), params: { amount: 1 }, as: :turbo_stream

    assert_response :not_found

    sign_in @game_master
    patch game_table_inventory_value_path(@game_table, "gold"), params: { amount: 1 }, as: :turbo_stream

    assert_response :not_found
    assert_equal 7, @other_character.reload.sheet["gold"]
  end

  test "nobody takes away an item of someone else's character, the game master neither" do
    dagger = @other_character.inventory_items.create!(key: "dagger", name: "Dague", quantity: 2)

    [@player, @game_master].each do |user|
      sign_in user
      delete game_table_inventory_item_path(@game_table, dagger), as: :turbo_stream

      assert_response :not_found
    end
    assert_equal 2, dagger.reload.quantity
  end

  test "the panel of a player holds their fight card, their abilities open « Compétences »" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-panel-character" do
      assert_select "[data-controller=fighter-card][data-fighter-card-name-value=Aria]"
    end
    assert_select "#game-room-own-abilities", count: 0
    assert_select "#game-room-panel-skills h3", text: "Caractéristiques"
  end

  test "the cameras have a place per person of the table at the top, sized and shown from their buttons and the settings" do
    without_livekit_server do
      sign_in @player
      get game_table_path(@game_table)
    end

    assert_select "section[data-controller=video-island] ul#game-room-video-places[data-turbo-permanent] li", count: 3
    assert_select "#game-room-video-places li", text: /Vous/, count: 1
    assert_select "section[data-controller=video-island] button[data-action='video-island#larger']"
    assert_select "#game-room-settings [data-controller=video-settings] [data-video-settings-target=size]", count: 4
    assert_select "#game-room-settings [data-video-settings-target=ownSwitch]", count: 0
    assert_select "#game-room-video-places li[data-video-own]", count: 1
    assert_select "[data-action='video-call#join']", count: 0
    assert_select "#game-room-settings [data-controller=video-devices]", count: 0
    assert_select "#game-room-settings", text: /Caméra, micro et son/
  end

  test "with a LiveKit server, the cameras join the call from the pill under them, with its buttons" do
    with_livekit_server do
      sign_in @player
      get game_table_path(@game_table)
    end

    assert_select "section[data-controller='video-island video-call'][data-video-call-token-url-value=?]",
                  game_table_video_token_path(@game_table)
    assert_select "#game-room-video-places li[data-video-identity]", count: 3
    # « Rejoindre » in the pill under the cameras, never on a place (decision of 1 December)
    assert_select "[data-video-island-target=controls] button[data-action='video-call#join']", text: /Rejoindre/
    assert_select "#game-room-video-places button[data-action='video-call#join']", count: 0
    assert_select "button[data-action='video-call#join']", count: 1
    assert_select "div#game-room-video-sounds[data-turbo-permanent][hidden]"
    assert_select "button[data-video-call-target=microphoneButton][aria-pressed=false][aria-label='Couper mon micro']"
    assert_select "button[data-video-call-target=cameraButton][aria-label='Couper ma caméra']"
    assert_select "button[data-action='video-call#leave'][aria-label='Quitter la visio']"
    assert_select "button[data-action='video-island#toggleOwnPlace'][aria-pressed=false][aria-label='Masquer ma vignette']"
    assert_select "#game-room-settings [data-controller=video-volume] input#game-room-video-volume[type=range][max='100']"
    other_identity = "participation-#{@game_table.participations.find_by(user: @other_player).id}"
    assert_select "#game-room-settings [data-controller=video-volume] input[type=range][data-identity=?]", other_identity
    assert_select "#game-room-settings [data-controller=video-volume] input[type=range][data-identity]", count: 2
    assert_select "#game-room-video-person-menu input#game-room-video-person-volume[type=range]"
    assert_select "#game-room-settings [data-video-settings-target=ownSwitch] [role=switch][aria-labelledby=?]",
                  "game-room-video-own-shown-label"
    assert_not_includes response.body, LivekitEnvironment::TEST_SERVER["LIVEKIT_API_SECRET"]
    assert_select "#game-room-video-places li[data-video-identity] button[data-action='video-call#openPersonMenu']",
                  count: 2
    assert_select "#game-room-video-person-menu[popover] [data-action='video-call#toggleSilence']"
    assert_select "#game-room-video-person-menu [data-action='video-call#toggleAside']"
    assert_select "#game-room-video-person-menu [data-action='video-call#muteForAll']", count: 0
    assert_select "section[data-video-call-mute-url-value]", count: 0
    assert_select "#game-room-settings [data-controller=video-devices]" do
      assert_select "select#game-room-video-camera[data-kind=videoinput] option[value='']", text: "Par défaut"
      assert_select "select#game-room-video-microphone[data-kind=audioinput]"
      assert_select "label[for=game-room-video-camera]", text: "Caméra"
    end
  end

  test "with a LiveKit server, the game master may cut the microphone of someone for everyone" do
    with_livekit_server do
      sign_in @game_master
      get game_table_path(@game_table)
    end

    assert_select "section[data-video-call-mute-url-value=?]", game_table_video_mute_path(@game_table)
    assert_select "#game-room-video-person-menu button[data-action='video-call#muteForAll']",
                  text: /Couper son micro pour tous/
  end

  test "the game master removes a player from the settings of the room, asked first, and comes back to them" do
    sign_in @game_master
    get game_table_path(@game_table)

    participation = @game_table.participations.find_by(user: @player)
    assert_select "#game-room-settings form[action=?][data-turbo-confirm=?][data-confirm-variant=danger]",
                  game_table_player_invitation_path(@game_table, participation),
                  "Retirer joueur de la table ? Son personnage « Aria » est supprimé, et joueur quitte la partie et la visio."
    assert_select "#game-room-settings button[aria-label=?]", "Retirer joueur de la table"
    assert_select "#game-room-settings button[aria-label=?]", "Retirer maitre de la table", count: 0

    assert_difference -> { @game_table.participations.count } => -1, -> { Character.count } => -1 do
      delete game_table_player_invitation_path(@game_table, participation), params: { back_to: "game_room" }
    end
    assert_redirected_to game_table_path(@game_table, settings: "participants")
  end

  test "removed from the room, a player leaves its list of participants in place: the room is not reloaded" do
    sign_in @game_master
    participation = @game_table.participations.find_by(user: @other_player)
    delete game_table_player_invitation_path(@game_table, participation), params: { back_to: "game_room" },
                                                                          as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=replace][target=game-room-settings-participants] template" do
      assert_select "li", text: /joueur/
      assert_select "li", text: /#{@other_player.username}/, count: 0
    end
    assert_select "turbo-stream[action=append][targets=body]", text: /autre/
  end

  test "a player cannot remove anyone from the settings of the room" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-settings button[aria-label^=Retirer]", count: 0
    other = @game_table.participations.find_by(user: @other_player)
    delete game_table_player_invitation_path(@game_table, other), params: { back_to: "game_room" }
    assert_response :not_found
    assert @game_table.participations.exists?(other.id)
  end

  test "the display lets each viewer hide the chat altogether" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-settings [data-controller=chat-visibility][hidden]", text: /Afficher le chat/ do
      assert_select "[role=switch][aria-labelledby=game-room-chat-shown-label]"
    end
    assert_select "aside[data-controller~=chat-island][data-action*='game-room-chat:change@window']"
  end

  test "the game master places a creature from its panel, a player has no such button" do
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "#game-room-npc-list button[data-action='room-board#takeCreature'][data-room-board-name-param=?]", "Gobelin"

    sign_in @player
    get game_table_path(@game_table)
    assert_select "button[data-action='room-board#takeCreature']", count: 0
  end

  test "a plain click on the map or a creature taken in hand closes the open panels" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "[data-controller~=game-room-panels][data-action~='room-board:plain-click->game-room-panels#closeFromBoard']"
    assert_select "[data-action~='room-board:creature-taken->game-room-panels#closeFromBoard']"
  end

  test "online, the simulated parts are hidden: no conditions; the turns, the quick sheets and placing are saved" do
    original_environment = Rails.env
    Rails.env = "production"
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "[data-start-turns]", text: /Lancer le tour par tour/
    assert_select "form[action='#{game_table_turn_by_turn_path(@game_table)}'] [data-start-turns]", count: 1
    assert_select "[data-room-board-target=creaturePlacer]:not([data-room-board-kind-param=pc])", count: 1
    assert_select "[data-action='fighter-card#changeHitPoints'], [data-action='fighter-card#openConditions']", count: 0
    # The window of a player's character places its token, saved too
    get game_table_character_sheet_path(@game_table, @character), headers: SHEET_FRAME_HEADERS
    assert_select "turbo-frame#character_sheet_dialog" do
      assert_select "[data-room-board-target=creaturePlacer][data-room-board-kind-param=pc]" \
                    "[data-room-board-id-param='#{@character.id}']", count: 1
    end
  ensure
    Rails.env = original_environment
  end

  test "the game master changes the hit points, temporary hit points and inspiration of a player, shared at once" do
    @game_table.sheet_template.update!(rest_rules: [{ "key" => "long_rest", "label" => "Repos long" }])
    @character.update_columns(sheet: @character.sheet.merge("hp" => { "current" => 10, "max" => 12 }))
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character), headers: SHEET_FRAME_HEADERS

    assert_select "turbo-frame#character_sheet_dialog" do
      assert_select "form[action=?] input[name=hit_points_delta][value='-1']",
                    game_table_character_vital_path(@game_table, @character)
      assert_select "form[action=?]", long_rest_game_table_character_vital_path(@game_table, @character)
    end

    assert_turbo_stream_broadcasts @game_table do
      patch game_table_character_vital_path(@game_table, @character), params: { hit_points_delta: -3 },
                                                                       as: :turbo_stream
    end
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-hit-points", text: %r{7/12}
    assert_equal 7, @character.reload.sheet.dig("hp", "current")

    post long_rest_game_table_character_vital_path(@game_table, @character), as: :turbo_stream
    assert_equal 12, @character.reload.sheet.dig("hp", "current")
  end

  test "the game master adjusts the bonus to the armour class of a player, and the armour class is shared at once" do
    @character.update_columns(sheet: @character.sheet.merge("intelligence" => 14, "hp" => { "current" => 10, "max" => 12 }))
    @character.inventory_items.create!(name: "Cotte de mailles", equipped: true,
                                       properties: { "armor_base" => 16, "armor_dexterity_cap" => 0 })
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character), headers: SHEET_FRAME_HEADERS

    assert_select "turbo-frame#character_sheet_dialog" do
      assert_select "#character-#{@character.id}-armor-class", text: "16"
      assert_select "form[action=?] input[name=adjust][value=armor_class_bonus]",
                    game_table_character_vital_path(@game_table, @character)
    end

    assert_turbo_stream_broadcasts @game_table do
      patch game_table_character_vital_path(@game_table, @character),
            params: { adjust: "armor_class_bonus", adjust_delta: 2 }, as: :turbo_stream
    end
    assert_equal 2, @character.reload.sheet["armor_class_bonus"]
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-armor-class", text: "18"
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-adjusted-armor_class_bonus",
                  text: "+2"
  end

  test "a player never adjusts the bonus to the armour class, and does not see it in their panel" do
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-panel-character input[name=adjust]", count: 0

    patch game_table_character_vital_path(@game_table, @character),
          params: { adjust: "armor_class_bonus", adjust_delta: 2 }, as: :turbo_stream

    assert_response :not_found
    assert_nil @character.reload.sheet["armor_class_bonus"]
  end

  test "at 0 hit points, a player rolls their death save, written in the chat; a hit at 0 is a failure" do
    @game_table.update!(template_snapshot: @game_table.template_snapshot.deep_merge("character_fields" => {
      "fields" => @game_table.template_snapshot.dig("character_fields", "fields") + DEATH_SAVE_FIELDS,
      "death_saves" => DEATH_SAVES
    }))
    @character.update_columns(sheet: @character.sheet.merge("hp" => { "current" => 0, "max" => 12 }))
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#character-#{@character.id}-death-saves form[action=?]",
                  death_save_game_table_character_vital_path(@game_table, @character)
    assert_select "#character-#{@character.id}-death-saves-window-bottom[data-shown=true] form[action=?]",
                  death_save_game_table_character_vital_path(@game_table, @character)

    post death_save_game_table_character_vital_path(@game_table, @character), as: :turbo_stream

    assert_response :success
    assert_equal 1, @character.reload.sheet.values_at("death_successes", "death_failures").compact.sum
    assert_match(/\Adeath_save_/, ChatMessage.last.event_key)
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-death-saves"
    # The content of the window only: the stage of its die stays while the change reaches the table
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-death-saves-window-bottom"
    # The die falls in the window of who rolled
    assert_select "turbo-stream[action=update][target=?] template [data-controller=dice-roll-animation]",
                  "character-#{@character.id}-death-save-stage"

    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "[id$=-death-saves-window]", count: 0
    patch game_table_character_vital_path(@game_table, @character), params: { hit_points_delta: -1 }, as: :turbo_stream
    assert_operator @character.reload.sheet["death_failures"].to_i, :>=, 1
    patch game_table_character_vital_path(@game_table, @character),
          params: { typed_amount: "7", typed_direction: "heal" }, as: :turbo_stream
    assert_equal 7, @character.reload.sheet.dig("hp", "current")
  end

  test "during the turns, a player down rolls their death save once, on their turn, then ends it from their card" do
    @game_table.update!(template_snapshot: @game_table.template_snapshot.deep_merge("character_fields" => {
      "fields" => @game_table.template_snapshot.dig("character_fields", "fields") + DEATH_SAVE_FIELDS,
      "death_saves" => DEATH_SAVES
    }))
    @character.update_columns(sheet: @character.sheet.merge("hp" => { "current" => 0, "max" => 12 }))
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    own = tavern.board_tokens.create!(character: @character, column: 1, row: 1, hidden: false, turn_position: 0)
    other = tavern.board_tokens.create!(character: @other_character, column: 3, row: 1, hidden: false, turn_position: 1)
    turns = @game_table.create_turn_by_turn!(status: :running, current_board_token: other)
    sign_in @player
    death_save = death_save_game_table_character_vital_path(@game_table, @character)

    post death_save, as: :turbo_stream
    assert_response :unprocessable_content
    assert_select "turbo-stream", text: /à votre tour, une fois/

    turns.update!(current_board_token: own)
    get game_table_path(@game_table)
    assert_select "#game-room-player-turn-card form[action=?]", death_save
    assert_select "#game-room-player-turn-card form[action=?]", game_table_turn_end_path(@game_table)
    post death_save, as: :turbo_stream
    assert_response :success
    post death_save, as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal 1, @character.reload.sheet.values_at("death_successes", "death_failures").compact.sum
    get game_table_path(@game_table)
    assert_select "#game-room-player-turn-card form[action=?]", death_save, count: 0
  end

  test "nobody rolls a death save above 0 hit points, nor for someone else's character" do
    @character.update_columns(sheet: @character.sheet.merge("hp" => { "current" => 5, "max" => 12 }))
    sign_in @player
    post death_save_game_table_character_vital_path(@game_table, @character), as: :turbo_stream
    assert_response :not_found

    sign_in @player
    post death_save_game_table_character_vital_path(@game_table, @other_character), as: :turbo_stream
    assert_response :not_found
  end

  test "a player spends a resource of their class, written in the chat; the game master gives it back with a rest" do
    @game_table.update!(template_snapshot: @game_table.template_snapshot.deep_merge("character_fields" => {
      "fields" => @game_table.template_snapshot.dig("character_fields", "fields").map do |field|
        next field unless field["key"] == "class"

        field.deep_merge("effects" => { "Mage" => { "resources" => [RESOURCE] } })
      end
    }))
    sign_in @player
    get game_table_path(@game_table)
    path = game_table_character_vital_resource_path(@game_table, @character, "arcane_recovery")
    assert_select "#character-#{@character.id}-resources form[action=?]", path

    patch path, params: { resource_change: "spend" }, as: :turbo_stream
    assert_equal({ "arcane_recovery" => 1 }, @character.reload.resources_used)
    assert_equal "resource_used", ChatMessage.last.event_key
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-resources"

    patch path, params: { resource_change: "spend" }, as: :turbo_stream
    assert_response :unprocessable_content

    sign_in @player
    post short_rest_game_table_character_vital_path(@game_table, @character), as: :turbo_stream
    assert_response :not_found

    sign_in @game_master
    post long_rest_game_table_character_vital_path(@game_table, @character), as: :turbo_stream
    assert_empty @character.reload.resources_used
  end

  test "a player spends a spell slot, written in the chat of the game master only; a long rest gives it back" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character), headers: SHEET_FRAME_HEADERS
    path = game_table_character_vital_spell_slot_path(@game_table, @character, 1)
    assert_select "#character-#{@character.id}-spell-slots form[action=?]", path

    sign_in @player
    patch path, params: { resource_change: "spend" }, as: :turbo_stream
    assert_equal({ "1" => 1 }, @character.reload.spell_slots_used)
    assert_predicate ChatMessage.last, :game_master_only?
    assert_equal "spell_slot_spent", ChatMessage.last.event_key

    2.times { patch path, params: { resource_change: "spend" }, as: :turbo_stream }
    assert_response :unprocessable_content

    sign_in @game_master
    post long_rest_game_table_character_vital_path(@game_table, @character), as: :turbo_stream
    assert_empty @character.reload.spell_slots_used
  end

  test "a player changes the hit points of their own character only, and never takes a long rest" do
    @character.update_columns(sheet: @character.sheet.merge("hp" => { "current" => 10, "max" => 12 }))
    @other_character.update_columns(sheet: @other_character.sheet.merge("hp" => { "current" => 10, "max" => 12 }))
    sign_in @player
    patch game_table_character_vital_path(@game_table, @character), params: { hit_points_delta: 1 }, as: :turbo_stream

    assert_equal 11, @character.reload.sheet.dig("hp", "current")

    patch game_table_character_vital_path(@game_table, @other_character), params: { hit_points_delta: -1 },
                                                                           as: :turbo_stream
    assert_response :not_found

    sign_in @player
    post long_rest_game_table_character_vital_path(@game_table, @character), as: :turbo_stream
    assert_response :not_found
    assert_equal 10, @other_character.reload.sheet.dig("hp", "current")
  end

  test "the chat has its handle, shown by its controller, and no button to fold it" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "aside[data-controller~=chat-island]" do
      assert_select "[role=separator][hidden][aria-controls=game-room-chat-body]"
      assert_select "button[aria-controls=game-room-chat-body]", count: 0
    end
  end

  test "the panel « Personnages » lists the players, then the NPCs and enemies, each put once a map" do
    @game_table.characters.create!(kind: :npc, name: "Maître Hobb", visible_to_players: false)
    @character.participation.update!(in_room: true)
    sign_in @game_master
    get game_table_path(@game_table)

    # Every player is listed and shown, in the room or not (Anthony, 5 December); the marker of their presence says
    # which are in it (the green dot)
    assert_select "#game-room-npc-list li:not(.hidden):has(#tokens-presence-#{@character.participation.id}[data-in-room])",
                  text: /Aria.*Joué par joueur.*Placer/m
    assert_select "#game-room-npc-list li:not(.hidden):has(#tokens-presence-#{@other_character.participation.id}:not([data-in-room]))",
                  text: /Borin/
    assert_select "#game-room-npc-list button[data-room-board-name-param=Aria]"
    # The line of a player opens the window of its sheet (Anthony, 6 December)
    assert_select "#game-room-npc-list a[href='#{game_table_character_sheet_path(@game_table, @character)}']" \
                  "[data-turbo-frame=character_sheet_dialog]", text: /Aria/
    titles_and_names = css_select("#game-room-npc-list h3, #game-room-npc-list li a[href*=npcs] > span:first-child")
    assert_equal(["Joueurs", "PNJ et ennemis", "Gobelin", "Maître Hobb"],
                 titles_and_names.map { |element| element.text.strip })
    assert_select "#game-room-npc-list button[data-room-board-name-param='Maître Hobb']"
    assert_select "#game-room-npc-list [data-room-board-one-of-a-kind-param]", count: 0
    assert_select "#game-room-npc-list a[href*='copy_of=']", count: 0
  end

  test "adding an NPC, an enemy, an item or a map opens its window in the room, never leaves it" do
    @game_table.sheet_template.catalog_entries.create!(kind: "monster", key: "wolf", name: "Loup", properties: {})
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "#game-room-panel-npcs a[href=?][data-turbo-frame=bestiary_dialog]", game_table_bestiary_path(@game_table)
    assert_select "#game-room-panel-npcs a[href=?][data-turbo-frame=npc_dialog]", new_game_table_npc_path(@game_table)
    assert_select "#game-room-npc-list a[data-turbo-frame=npc_dialog]", text: /Gobelin/
    assert_select "#game-room-panel-npcs a[href=?]", game_table_preparation_path(@game_table, tab: "npcs"), count: 0
    assert_select "dialog#npc-dialog, dialog#bestiary-dialog, dialog#catalog-entry-dialog, dialog#map-dialog", count: 4

    open_room_panel(@game_table, "items")
    assert_select "#game-room-panel-items-content a[href=?][data-turbo-frame=catalog_entry_dialog]",
                  new_game_table_catalog_entry_path(@game_table, kind: "item")
    assert_select "a[href^=?]", game_table_preparation_path(@game_table, tab: "catalog"), count: 0
    open_room_panel(@game_table, "maps")
    assert_select "#game-room-panel-maps-content a[href=?][data-turbo-frame=map_dialog]",
                  new_game_table_game_map_path(@game_table)
    assert_select "a[href=?]", game_table_preparation_path(@game_table, tab: "maps"), count: 0
  end

  test "a player gets their own sheet, and nothing of the game master" do
    sign_in @player
    get game_table_path(@game_table)

    assert_equal PLAYER_TOOLS, tool_names
    assert_select "#game-room-panel-character a[href=?][data-turbo-frame=?]", edit_character_path(@character),
                  GameRoomHelper::SHEET_FRAME, text: /Modifier ma fiche/
    assert_equal %w[En\ jeu Inventaire Compétences Détails], css_select("#game-room-panel-character [role=tab]").map { |tab| tab.text.strip }
    assert_select "#game-room-panel-character[data-window] h2", text: @character.name
    assert_select "#game-room-panel-details", text: /Niveau/
    assert_select "#game-room-panel-npcs, #game-room-panel-items, #game-room-panel-maps", count: 0
    assert_no_match(/Gobelin/, response.body)
    assert_select "dialog#npc-dialog, dialog#bestiary-dialog, dialog#catalog-entry-dialog, dialog#map-dialog", count: 0
    assert_select "#game-room-settings [role=tab]", text: /Participants|Visio et son|Affichage/, count: 3
    assert_select "#game-room-settings", text: /Borin/
    assert_select "#game-room-settings input#game-room-invitation-link", count: 0
    assert_select "#game-room-settings form[action=?]", game_table_settings_path(@game_table), count: 0
  end

  test "the settings of the game master hold the players, the invitation link and the rules, saved back to the room" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "button[data-action='game-room-panels#openSettings'][aria-label=?]", "Paramètres"
    assert_select "#game-room-settings input#game-room-invitation-link[value$=?]", @game_table.invite_token
    assert_select "#game-room-settings a[href^='/game_tables/#{@game_table.id}/']", count: 0

    patch game_table_settings_path(@game_table), params: { back_to: "game_room", game_table: { starting_level: 4 } }
    assert_redirected_to game_table_path(@game_table, settings: "rules")
    assert_equal 4, @game_table.reload.starting_level

    get game_table_path(@game_table, settings: "rules")
    assert_select "[data-game-room-panels-settings-open-value=true]"
  end

  test "the display lets the bar unfold on hover or not, a choice of this browser" do
    sign_in @player
    get game_table_path(@game_table)

    assert_select "#game-room-settings [data-controller=toolbar-hover][hidden]", text: /Déplier la barre au survol/ do
      assert_select "[role=switch][aria-labelledby=game-room-toolbar-hover-label]"
    end
  end

  # In the small island at the top left (game_rooms/_top_bar)
  test "leaving the game is asked first" do
    sign_in @player
    get game_table_path(@game_table)

    question = "Quitter la partie « La Crypte » ? Vous la retrouverez dans « Mes tables »."
    assert_select "form[action=?][method=get][data-turbo-confirm=?][data-confirm-button=?]",
                  game_tables_path, question, "Quitter la partie", count: 1 do
      assert_select "input[type=hidden][name=table][value=?]", @game_table.id.to_s
    end
    assert_select "form[data-turbo-confirm] button[aria-label=?]", "Quitter la partie"
  end

  test "the game master opens the window of any player, in tabs, without the button to change their sheet" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @other_character),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }

    assert_response :success
    assert_select "turbo-frame#character_sheet_dialog h2#character-sheet-dialog-title", text: /Borin/
    assert_select "[role=tab]", text: "En jeu"
    assert_select "#character-window-panel-in_play form[action=?]",
                  game_table_character_vital_path(@game_table, @other_character)
    assert_select "a[href=?]", edit_character_path(@other_character), count: 0
  end

  test "a player changes their character in the window of the room, « Ma fiche » sent again once saved" do
    sign_in @player
    frame = { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    get edit_character_path(@character), headers: frame

    assert_select "turbo-frame##{GameRoomHelper::SHEET_FRAME}" do
      assert_select "h2#character-sheet-dialog-title", text: "Modifier Aria"
      assert_select "form[action=?]", character_path(@character)
      assert_select "button[data-action='frame-dialog#close']", text: "Annuler"
    end

    patch character_path(@character), params: { character: { name: "Aria la Brave" } }, headers: frame,
                                      as: :turbo_stream

    assert_response :success
    assert_select "turbo-stream[action=update][target=game-room-panel-character-box][method=morph]", text: /Aria la Brave/
    assert_equal "Aria la Brave", @character.reload.name
  end

  test "a player reads their own sheet, with the button to change it" do
    sign_in @player
    get game_table_character_sheet_path(@game_table, @character)

    assert_response :success
    assert_select "a[href=?]", edit_character_path(@character)
  end

  test "a player cannot read the sheet of another player, nor someone who is not at the table" do
    sign_in @player
    get game_table_character_sheet_path(@game_table, @other_character)
    assert_response :not_found

    invited = create_user("invite")
    @game_table.participations.create!(user: invited, role: :player, status: :pending)
    sign_in invited
    get game_table_character_sheet_path(@game_table, @character)
    assert_response :not_found
  end

  test "a table of « Plateau libre » leaves out the bestiary, the items, the rests and the empty groups" do
    free_board = SheetTemplates::Loader.new(Rails.root.join("db/seeds/sheet_templates/free_board.fr.json")).call
    @game_table.update!(sheet_template: free_board, template_snapshot: free_board.snapshot)
    @character.update!(sheet: { "notes" => "Une corde" })

    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "#game-room-panel-npcs a[href=?]", game_table_bestiary_path(@game_table), count: 0
    assert_select "#game-room-panel-npcs a[href=?]", new_game_table_npc_path(@game_table), text: /Créer un PNJ/
    assert_not_includes tool_names, "Objets"
    assert_select "[aria-label*=initiative]", count: 0
    get game_table_character_sheet_path(@game_table, @character), headers: SHEET_FRAME_HEADERS
    assert_select "form[action=?]", long_rest_game_table_character_vital_path(@game_table, @character), count: 0
    assert_select "form[action=?]", short_rest_game_table_character_vital_path(@game_table, @character), count: 0
    # No initiative in the template: none simulated on the strip (« INIT. 5 » before), the portraits say the name alone
    assert_select "#character_sheet_dialog dt", text: /init/i, count: 0

    sign_in @player
    get game_table_path(@game_table)

    assert_not_includes tool_names, "Inventaire"
    assert_not_includes css_select("nav [role=group] > span[id^=game-room-tool-group]").map(&:text), "Biblio."
    assert_select "#game-room-panel-details", text: /Une corde/
  end

  private

  # The class Mage names a feature, which the catalog of the template describes
  def give_the_mage_a_feature
    snapshot = @game_table.template_snapshot.deep_dup
    class_field = snapshot["character_fields"]["fields"].find { |field| field["key"] == "class" }
    class_field["effects"]["Mage"]["features_by_level"] = { "1" => ["arcane-recovery"] }
    @game_table.update!(template_snapshot: snapshot)
    @game_table.sheet_template.catalog_entries.create!(kind: "feature", key: "arcane-recovery",
                                                       name: "Restauration arcanique",
                                                       description: "Regagne des emplacements.")
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end

  def create_character(user, name)
    participation = @game_table.participations.create!(user: user, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: name,
                                    sheet: { "class" => "Mage" })
  end

  def tool_names
    css_select("nav[aria-label='Outils de la partie'] a[data-panel-id], nav[aria-label='Outils de la partie'] button[data-action='room-map-editor#open']")
      .pluck("aria-label")
  end
end
