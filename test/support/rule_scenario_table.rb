# The table of the rule scenarios (test/scenarios): the real « Fantasy héroïque » and its catalogues, as the seed loads
# them, a game master, heroes built like the seed (choices and their effects, scores, spells, weapons) and a hall of
# 30 × 30 cells on the board. Each test of a scenario is a rule of the SRD 5.2.1 played in the game room
module RuleScenarioTable
  CATALOG_KINDS = %w[items magic spells monsters features].freeze

  # The faces the dice give, in order: a scenario never rolls at random
  class FixedDice
    def initialize(*faces)
      @faces = faces
    end

    def rand(range)
      @faces.shift or raise ArgumentError, "no face left for #{range}"
    end
  end

  def build_the_table(starting_level:)
    @game_table = GameTable.new(name: "Scénario", starting_level:, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(heroic_fantasy)
    @game_table.save!
    @game_master = create_user("meneuse")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    build_the_hall
  end

  # A finished character and its player: its spellbook (choices[:spellbook], a wizard), spells, then its equipment,
  # equipped
  def add_hero(name, scores:, spell_keys: [], items: [], **choices)
    spellbook = choices.delete(:spellbook).to_a
    user = create_user(name.parameterize)
    participation = @game_table.participations.create!(user:, role: :player)
    sheet = fantasy_sheet(**choices).merge(scores.stringify_keys)
    character = participation.build_character(game_table: @game_table, name:, status: "draft", sheet:)
    choose_the_spells(character, spell_keys, spellbook)
    character.complete_creation
    character.save!
    items.each { |key| give(character, key, equipped: true) }
    [user, character]
  end

  def give(character, key, kind: "item", quantity: 1, equipped: false)
    entry = Catalogs::TableCatalog.new(@game_table).entries(kind).find_by!(key:)
    attributes = InventoryItem.from_entry(entry, quantity:).attributes.compact
    character.inventory_items.create!(attributes.merge("equipped" => equipped))
  end

  def creatures(key, quantity: 1)
    Catalogs::CreatureCopier.new(@game_table).call(key, quantity:)
  end

  def place(character, column, row, number: nil)
    @hall.board_tokens.create!(character:, column:, row:, hidden: false, number:)
  end

  # The fighters in the order given, the first one playing
  def start_the_turns(*tokens)
    tokens.each_with_index { |token, position| token.update!(turn_position: position) }
    @game_table.create_turn_by_turn!(status: :running, current_board_token: tokens.first)
  end

  def give_the_turn_to(token)
    @game_table.turn_by_turn.update!(current_board_token: token)
  end

  def weapon_line(character, weapon_name)
    CharacterSheets::WeaponAttacks.new(character).call.index { |line| line["name"] == weapon_name } or
      raise ArgumentError, "#{character.name} holds no #{weapon_name}"
  end

  # The attack, then its damage when it hits, as the player rolls them in two steps
  def weapon_attack(token, weapon_name, target, *faces)
    dice = FixedDice.new(*faces)
    result = TurnAttacks::WeaponAttack.new(token, weapon_line(token.character, weapon_name), target.id,
                                           random: dice).call
    return result unless result.chat_message.event_params["damage_pending"]

    TurnAttacks::WeaponDamage.new(token, result.chat_message.id, random: dice).call
    result.chat_message.reload
    result
  end

  # A creature attacks with its first attack, as the game master does from « Attaquer », then the server follows the
  # hit as GameTables::BoardTokens::AttackRollsController does (the reaction offered to the player)
  def creature_attack(token, target, part, *faces)
    attack = token.character.sheet["attacks"].first
    aimed = TurnAttacks::CreatureTargets.new(token).find(target.id.to_s)
    DiceRolls::CreatureAttackRecorder.new(token, attack, part, target: aimed, random: FixedDice.new(*faces)).call
    line = last_line
    ReactionOffers::Offer.new(line).call if part == "hit"
    line
  end

  def last_line = @game_table.chat_messages.order(:id).last

  # What the table reads in the feed, in French
  def feed_text(line = last_line)
    I18n.with_locale(:fr) { ApplicationController.helpers.chat_event_text(line).to_s.squish }
  end

  def current_hit_points(character) = character.reload.hit_points["current"]

  def wound(character, damage)
    character.change_hit_points(-damage)
    character.save!
  end

  private

  def choose_the_spells(character, spell_keys, spellbook)
    character.choose_spellbook(spellbook) if spellbook.any?
    character.choose_spells(spell_keys)
  end

  def heroic_fantasy
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    CATALOG_KINDS.each do |kind|
      Catalogs::Loader.new(Rails.root.join("db/seeds/catalogs/heroic_fantasy_#{kind}.fr.json")).call
    end
    template
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, locale: "fr",
                 password: ActiveSupport::TestCase::TEST_PASSWORD)
  end

  def fantasy_sheet(class_name:, background:, species:, subclass: nil, size: "Moyenne")
    chosen = { "class" => class_name, "subclass" => subclass, "background" => background, "species" => species,
               "size" => size }.compact
    CharacterSheets::ChoiceEffectsApplier.new(fields: @game_table.character_sheet_fields, previous_sheet: {})
                                         .call(@game_table.character_values_from_table.merge(chosen))
  end

  def build_the_hall
    floors = (0..29).to_a.product((0..29).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @hall = @game_table.game_maps.create!(name: "Salle", columns: 30, rows: 30,
                                          layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, @hall).call
  end
end
