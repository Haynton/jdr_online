require "test_helper"

# A small template that follows every rule, then one change per test that breaks one of them
class SheetTemplateValidatorTest < ActiveSupport::TestCase
  DEFAULT_STEPS = [
    { "key" => "identity", "label" => "Personnage", "sections" => ["Identité"], "asks_name" => true },
    { "key" => "abilities", "label" => "Caractéristiques", "sections" => %w[Caractéristiques Combat] }
  ].freeze
  DICE_ROLLS = {
    "modes" => [{ "key" => "advantage", "label" => "Avantage", "help" => "Deux d20, le meilleur.", "dice" => 2,
                  "keep" => "highest" }],
    "initiative" => { "label" => "Initiative", "sides" => 20, "modifier_from" => "proficiency_bonus",
                      "npc_modifier_from" => "dexterity" }
  }.freeze

  test "a template that follows the rules is valid" do
    assert_predicate build_template, :valid?
  end

  test "a template without fields is valid" do
    assert_predicate SheetTemplate.new(name: "Vide", locale: "fr"), :valid?
  end

  test "a key used twice is refused" do
    template = build_template { |fields| fields << { "key" => "strength", "label" => "Force bis", "type" => "text" } }

    assert_error template, :duplicate_key, "Fiche du personnage\u00A0: la clé « strength » est utilisée par deux champs"
  end

  test "a key is in snake_case: lower case letters, digits and _, a letter first" do
    ["Points de vie", "1st_level", "vitalité", "hp<script>", ""].each do |key|
      template = build_template { |fields| field(fields, "level")["key"] = key }

      assert_error template, :invalid_key
    end
  end

  test "a label is filled in, on one line, and not too long; any other text is fine" do
    ["", "   ", "Points\nde vie", "Points\tde vie", "x" * 61].each do |label|
      template = build_template { |fields| field(fields, "level")["label"] = label }

      assert_error template, :invalid_label
    end
    template = build_template { |fields| field(fields, "level")["label"] = "Niveau <b>d'âme</b> & « esprit »" }
    assert_predicate template, :valid?
  end

  test "a step has a key in snake_case and a label" do
    steps = DEFAULT_STEPS.map(&:dup)
    steps.first["key"] = "Personnage"
    steps.last.delete("label")
    template = build_template(steps: steps)

    assert_error template, :invalid_step_key
    assert_error template, :invalid_step_label
  end

  test "a step may say what it is for in a sentence of one line, 200 characters at most" do
    [[nil, true], ["Donnez-lui un nom.", true], ["Une ligne\npuis une autre", false], ["a" * 201, false],
     ["  ", false]].each do |intro, valid|
      steps = DEFAULT_STEPS.map(&:dup)
      steps.first["intro"] = intro unless intro.nil?
      template = build_template(steps: steps)

      if valid
        assert_predicate template, :valid?, intro.inspect
      else
        assert_error template, :invalid_step_intro
      end
    end
  end

  test "a list draws its options as cards with an icon of the app for each of its options" do
    assert_predicate build_template { |fields| field(fields, "class")["icons"] = { "Guerrier" => "swords" } }, :valid?
    assert_error build_template { |fields| field(fields, "class")["icons"] = { "Guerrier" => "dragon" } },
                 :unknown_icon
    assert_error build_template { |fields| field(fields, "class")["icons"] = { "Mage" => "swords" } },
                 :unknown_option
  end

  test "a list drawn as tall cards gives a tagline to its own options, and a rune of a class is an icon" do
    tall = build_template do |fields|
      field(fields, "class").merge!("icons" => { "Guerrier" => "rune_fighter" }, "cards" => "tall",
                                    "taglines" => { "Guerrier" => "Armes et armures" })
    end
    assert_predicate tall, :valid?
    assert_error build_template { |fields| field(fields, "class")["cards"] = "huge" }, :unknown_parameter_value
    assert_error build_template { |fields| field(fields, "class")["taglines"] = { "Mage" => "Arcanes" } },
                 :unknown_option
  end

  test "a coin is struck in one of the metals the purse knows" do
    assert_predicate build_template { |fields| field(fields, "level")["coin_metal"] = "gold" }, :valid?
    assert_error build_template { |fields| field(fields, "level")["coin_metal"] = "bronze" }, :unknown_parameter_value
  end

  test "each setting holds a value of its kind, of its list, and a minimum under its maximum" do
    template = build_template do |fields|
      field(fields, "level")["max"] = "vingt"
      field(fields, "level")["min"] = 25
      field(fields, "hp")["on_rest"] = "sleep"
    end

    assert_error template, :invalid_parameter_value,
                 "Fiche du personnage › Niveau\u00A0: le réglage «\u00A0max\u00A0» doit être un nombre entier"
    assert_error template, :unknown_parameter_value
    template = build_template do |fields|
      field(fields, "level")["min"] = 25
    end
    assert_error template, :min_above_max
  end

  test "a type the registry does not know is refused" do
    template = build_template { |fields| fields << { "key" => "luck", "label" => "Chance", "type" => "luck" } }

    assert_error template, :unknown_type
  end

  test "a setting the type does not declare is refused, a typo too" do
    template = build_template { |fields| field(fields, "level")["maxx"] = 20 }

    assert_error template, :unknown_parameter
  end

  test "the weapon attacks name an ability, the proficiency bonus and the list of the class of the character sheet" do
    attacks = { "melee_ability" => "strength", "ranged_ability" => "strength", "proficiency" => "proficiency_bonus",
                "training_from" => "class", "two_handed_label" => "à deux mains" }
    assert_predicate template_with_weapon_attacks(attacks), :valid?

    assert_error template_with_weapon_attacks(attacks.merge("ranged_ability" => "class")), :invalid_weapon_attacks_field
    assert_error template_with_weapon_attacks(attacks.merge("reach" => 2)), :unknown_weapon_attacks_parameter
    assert_error template_with_weapon_attacks(attacks.except("melee_ability")), :missing_weapon_attacks_parameter
    assert_error template_with_weapon_attacks(attacks.merge("two_handed_label" => "")), :invalid_weapon_attacks_label
  end

  test "in the room, a weapon attack spends an action of the turn and rolls with a mode the template declares" do
    attacks = { "melee_ability" => "strength", "ranged_ability" => "strength", "turn_action" => "action",
                "long_range_mode" => "disadvantage", "critical_hit" => 20, "critical_miss" => 1 }
    template = template_with_weapon_attacks(attacks)
    template.character_fields["turn_actions"] = [{ "key" => "action", "label" => "Action" }]
    template.character_fields["dice_rolls"] = { "modes" => [{ "key" => "disadvantage", "label" => "Désavantage",
                                                              "dice" => 2, "keep" => "lowest" }] }
    assert_predicate template, :valid?

    assert_error template.tap { attacks["turn_action"] = "bonus_action" }, :invalid_weapon_attacks_turn_action
    attacks["turn_action"] = "action"
    assert_error template.tap { attacks["opportunity_turn_action"] = "reaction" }, :invalid_weapon_attacks_turn_action,
                 "Les attaques d'arme : « opportunity_turn_action » doit désigner une action d'un tour du modèle"
    attacks.delete("opportunity_turn_action")
    assert_error template.tap { attacks["long_range_mode"] = "advantage" }, :invalid_weapon_attacks_mode
    attacks["long_range_mode"] = "disadvantage"
    assert_error template.tap { attacks["critical_hit"] = 21 }, :invalid_weapon_attacks_critical
    assert_error template.tap { attacks["critical_hit"] = "20" }, :invalid_weapon_attacks_critical
  end

  test "the general actions of a turn each spend an action of the turn, with an effect the registry knows" do
    actions = [{ "key" => "dash", "label" => "Foncer", "help" => "Votre vitesse une fois de plus.",
                 "turn_action" => "action", "effect" => "dash" }]
    template = with_turn_actions([{ "key" => "action", "label" => "Action" }])
    template.character_fields.merge!("general_actions" => actions, "improvised_action" => { "turn_action" => "action" })
    assert_predicate template, :valid?

    assert_error template.tap { actions.first["effect"] = "fly" }, :invalid_general_action_effect
    actions.first["effect"] = "dash"
    assert_error template.tap { actions.first["turn_action"] = "reaction" }, :invalid_general_action_turn_action
    actions.first["turn_action"] = "action"
    assert_error template.tap { actions << actions.first.dup }, :duplicate_general_action
    actions.pop
    assert_error template.tap { actions.first["help"] = "x" * 161 }, :invalid_general_action_help
    actions.first["help"] = nil
    assert_error template.tap { template.character_fields["improvised_action"] = { "turn_action" => "bonus" } },
                 :invalid_improvised_action
    template.character_fields["improvised_action"] = { "turn_action" => "action" }
    described = { "turn_action" => "reaction", "text" => "x" }
    assert_error template.tap { template.character_fields["improvised_reaction"] = described }, :invalid_improvised_reaction
  end

  test "using an item spends an action of the turn, by category of item, and swapping a weapon another" do
    potion = { "category" => "Potion", "turn_action" => "bonus_action", "consumed" => true }
    item_uses = { "turn_action" => "action", "categories" => [potion], "weapon_swap" => "interaction" }
    template = with_turn_actions(%w[action bonus_action interaction].map { |key| { "key" => key, "label" => key } })
    template.character_fields["item_uses"] = item_uses
    assert_predicate template, :valid?

    assert_error template.tap { potion["turn_action"] = "reaction" }, :invalid_item_use_category_rule
    potion["turn_action"] = "bonus_action"
    assert_error template.tap { potion["consumed"] = "yes" }, :invalid_item_use_category_rule
    potion["consumed"] = true
    assert_error template.tap { item_uses["categories"] << potion.dup }, :duplicate_item_use_category
    item_uses["categories"].pop
    assert_error template.tap { item_uses["weapon_swap"] = "reaction" }, :invalid_item_use_weapon_swap
    item_uses["weapon_swap"] = "interaction"
    assert_error template.tap { item_uses.delete("turn_action") }, :invalid_item_use_turn_action
  end

  test "casting a spell spends the action of the turn its casting time names, read in the fields of the spells" do
    bonus = { "casting_time" => "Action bonus", "turn_action" => "bonus_action" }
    spell_casting = { "casting_time_from" => "casting_time", "concentration_from" => "concentration",
                      "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" }, bonus] }
    template = with_turn_actions(%w[action bonus_action].map { |key| { "key" => key, "label" => key } })
    template.spell_fields = { "fields" => [{ "key" => "casting_time", "label" => "Incantation", "type" => "text" },
                                           { "key" => "concentration", "label" => "Concentration", "type" => "boolean" }] }
    template.character_fields["spell_casting"] = spell_casting
    assert_predicate template, :valid?

    assert_error template.tap { bonus["turn_action"] = "reaction" }, :invalid_spell_casting_time
    bonus["turn_action"] = "bonus_action"
    assert_error template.tap { spell_casting["casting_times"] << bonus.dup }, :duplicate_spell_casting_time
    spell_casting["casting_times"].pop
    assert_error template.tap { spell_casting["casting_time_from"] = "concentration" }, :invalid_spell_casting_time_from
    spell_casting["casting_time_from"] = "casting_time"
    assert_error template.tap { spell_casting["concentration_from"] = "casting_time" }, :invalid_spell_concentration_from
  end

  test "the triggers of the reactions name the list field of the spells, each option a trigger the server detects" do
    triggers = [{ "option" => "Touché", "trigger" => "hit" }, { "option" => "Chute", "trigger" => "fall" }]
    settings = { "trigger_from" => "reaction_trigger", "triggers" => triggers }
    template = with_turn_actions([{ "key" => "action", "label" => "Action" }])
    template.spell_fields = { "fields" => [{ "key" => "casting_time", "label" => "Incantation", "type" => "text" },
                                           { "key" => "reaction_trigger", "label" => "Déclencheur", "type" => "choice",
                                             "options" => %w[Touché Chute] }] }
    template.character_fields["spell_casting"] = { "casting_time_from" => "casting_time", "reaction_triggers" => settings,
                                                   "casting_times" => [{ "casting_time" => "Action",
                                                                         "turn_action" => "action" }] }
    assert_predicate template, :valid?

    assert_error template.tap { triggers.last["trigger"] = "sneeze" }, :invalid_spell_reaction_triggers
    triggers.last["trigger"] = "fall"
    assert_error template.tap { triggers.pop }, :invalid_spell_reaction_triggers
    triggers << { "option" => "Chute", "trigger" => "fall" }
    assert_error template.tap { settings["trigger_from"] = "casting_time" }, :invalid_spell_reaction_triggers
  end

  test "the area of a spell names its fields, and gives each option of its shape a geometry the map draws" do
    shapes = [{ "shape" => "Sphère", "geometry" => "sphere" }, { "shape" => "Ligne", "geometry" => "line" }]
    area = { "shape_from" => "area_shape", "size_from" => "area_size", "width_from" => "area_width",
             "shapes" => shapes }
    template = with_turn_actions([{ "key" => "action", "label" => "Action" }])
    template.spell_fields = { "fields" => [{ "key" => "casting_time", "label" => "Incantation", "type" => "text" },
                                           { "key" => "area_shape", "label" => "Forme", "type" => "choice",
                                             "options" => %w[Sphère Ligne] },
                                           { "key" => "area_size", "label" => "Taille", "type" => "number" },
                                           { "key" => "area_width", "label" => "Largeur", "type" => "number" }] }
    template.character_fields["spell_casting"] = { "casting_time_from" => "casting_time", "area" => area,
                                                   "casting_times" => [{ "casting_time" => "Action",
                                                                         "turn_action" => "action" }] }
    assert_predicate template, :valid?

    assert_error template.tap { shapes.last["geometry"] = "wall" }, :invalid_spell_area
    shapes.last["geometry"] = "line"
    assert_error template.tap { shapes.pop }, :invalid_spell_area
    shapes << { "shape" => "Ligne", "geometry" => "line" }
    assert_error template.tap { area["width_from"] = "casting_time" }, :invalid_spell_area
    area["width_from"] = "area_width"
    assert_error template.tap { area.delete("size_from") }, :invalid_spell_area
    area["size_from"] = "area_size"
    assert_error template.tap { area["radius_from"] = "area_size" }, :invalid_spell_area
  end

  test "the saving throw of concentration rolls a field of the sheet, its difficulty in positive whole numbers" do
    save = { "field" => "strength", "minimum" => 10, "damage_divisor" => 2, "maximum" => 30 }
    spell_casting = { "casting_time_from" => "casting_time", "concentration_save" => save,
                      "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" }] }
    template = with_turn_actions([{ "key" => "action", "label" => "Action" }])
    template.spell_fields = { "fields" => [{ "key" => "casting_time", "label" => "Incantation", "type" => "text" }] }
    template.character_fields["spell_casting"] = spell_casting
    assert_predicate template, :valid?

    assert_error template.tap { save["field"] = "level" }, :invalid_spell_concentration_save
    save["field"] = "strength"
    assert_error template.tap { save["damage_divisor"] = 0 }, :invalid_spell_concentration_save
    save["damage_divisor"] = 2
    assert_error template.tap { save["minimum"] = 40 }, :invalid_spell_concentration_save
    save["minimum"] = 10
    assert_error template.tap { save.delete("maximum") }, :invalid_spell_concentration_save
  end

  test "a stance spends a resource an option gives, and grants defenses by kind" do
    template = build_template do |fields|
      fields.first["effects"]["Guerrier"] = fields.first["effects"]["Guerrier"].merge(
        "resources" => [{ "key" => "second_wind", "label" => "Second souffle", "uses" => [1] * 20,
                          "recovery" => "short_rest" }]
      )
    end
    stance = { "key" => "fury", "label" => "Furie", "resource" => "second_wind",
               "damage_defenses" => { "resistance" => ["fire"] } }
    template.character_fields["stances"] = [stance]
    assert_predicate template, :valid?

    assert_error template.tap { stance["resource"] = "rage" }, :invalid_stance
    stance["resource"] = "second_wind"
    assert_error template.tap { stance["damage_defenses"] = { "armor" => ["fire"] } }, :invalid_stance
    stance["damage_defenses"] = { "resistance" => ["fire"] }
    stance["weapon_damage_bonus"] = { "ability" => "strength", "by_level" => [2, 3] }
    assert_predicate template, :valid?
    assert_error template.tap { stance["weapon_damage_bonus"] = { "ability" => "strength", "by_level" => ["2"] } },
                 :invalid_stance
    assert_error template.tap { stance["weapon_damage_bonus"] = { "by_level" => [2], "dice" => "1d6" } },
                 :invalid_stance
  end

  test "an option may grant damage defenses by kind, never an unknown kind" do
    template = build_template do |fields|
      fields.first["effects"]["Guerrier"] = fields.first["effects"]["Guerrier"].merge(
        "damage_defenses" => { "shield" => ["fire"] }
      )
    end

    assert_error template, :unknown_effect_value
  end

  test "an option of a class may give a mode of the dice to the saving throw of concentration, a mode declared" do
    option = { "key" => "eldritch-mind", "label" => "Esprit occulte", "description" => "Avantage.",
               "effects" => { "concentration_save_mode" => "advantage" } }
    template = build_template
    template.character_fields["dice_rolls"] = { "modes" => [{ "key" => "advantage", "label" => "Avantage", "dice" => 2,
                                                              "keep" => "highest" }] }
    template.character_fields["class_choices"] = [{ "key" => "invocations", "label" => "Invocations",
                                                    "changes" => "level_up_one", "options" => [option] }]
    assert_predicate template, :valid?

    assert_error template.tap { option["effects"]["concentration_save_mode"] = "luck" }, :invalid_class_choice_option
  end

  test "a casting time may be listed without an action of the turn, for its pill; the others are named once" do
    spell_casting = { "casting_time_from" => "casting_time", "other_casting_times_label" => "Plus long",
                      "casting_times" => [{ "casting_time" => "Action", "turn_action" => "action" },
                                          { "casting_time" => "Réaction" }] }
    template = with_turn_actions([{ "key" => "action", "label" => "Action" }])
    template.spell_fields = { "fields" => [{ "key" => "casting_time", "label" => "Incantation", "type" => "text" }] }
    template.character_fields["spell_casting"] = spell_casting
    assert_predicate template, :valid?

    assert_error template.tap { spell_casting["other_casting_times_label"] = "Plus\nlong" },
                 :invalid_spell_other_casting_times_label
  end

  test "a casting time spent out of its turn names the action it spends" do
    reaction = { "casting_time" => "Réaction", "turn_action" => "reaction", "out_of_turn" => true }
    spell_casting = { "casting_time_from" => "casting_time", "casting_times" => [reaction] }
    template = with_turn_actions([{ "key" => "reaction", "label" => "Réaction" }])
    template.spell_fields = { "fields" => [{ "key" => "casting_time", "label" => "Incantation", "type" => "text" }] }
    template.character_fields["spell_casting"] = spell_casting
    assert_predicate template, :valid?

    assert_error template.tap { reaction.delete("turn_action") }, :invalid_spell_casting_time
    reaction["turn_action"] = "reaction"
    assert_error template.tap { reaction["out_of_turn"] = "oui" }, :invalid_spell_casting_time
  end

  test "a list with labels gives a name to each of its options" do
    named_list = { "key" => "rank", "label" => "Rang", "type" => "choice", "options" => %w[low high],
                   "labels" => %w[Bas Haut], "section" => "Identité" }
    assert_predicate build_template { |fields| fields << named_list }, :valid?

    assert_error build_template { |fields| fields << named_list.merge("labels" => ["Bas"]) },
                 :labels_not_matching_options
  end

  test "a list on a grid holds each of its options once, a row per value of its rows, a cell per column" do
    grid = { "columns" => { "label" => "Ordre", "values" => %w[Loyal Chaotique] },
             "rows" => { "label" => "Morale", "values" => %w[Bon Mauvais] },
             "options" => [["Loyal bon", "Chaotique bon"], ["Loyal mauvais", "Chaotique mauvais"]],
             "meanings" => { "Loyal bon" => "Fait le bien." } }
    grid_list = { "key" => "alignment", "label" => "Alignement", "type" => "choice", "section" => "Identité",
                  "options" => grid["options"].flatten, "grid" => grid }
    with_list = ->(list) { build_template { |fields| fields << list } }

    assert_predicate with_list.call(grid_list), :valid?
    assert_error with_list.call(grid_list.merge("grid" => grid.merge("options" => [grid["options"].first]))),
                 :invalid_grid
    assert_error with_list.call(grid_list.merge("options" => grid_list["options"] + ["Neutre"])), :invalid_grid
    assert_error with_list.call(grid_list.merge("grid" => grid.merge("meanings" => { "Neutre" => "?" }))),
                 :unknown_option
  end

  test "a feat names its emblem among the icons of the app" do
    with_feat = lambda do |feat|
      build_template.tap do |template|
        template.character_fields["feat_categories"] = { "general" => "Don général" }
        template.character_fields["feats"] = [{ "key" => "alert", "category" => "general" }.merge(feat)]
      end
    end

    assert_predicate with_feat.call("icon" => "eye"), :valid?
    assert_error with_feat.call("icon" => "dragon"), :invalid_feat
  end

  test "a field shown only with some values names a list of the same part, and some of its options" do
    shown_with = { "field" => "class", "values" => ["Guerrier"] }
    field = { "key" => "rage", "label" => "Rage", "type" => "text", "section" => "Identité",
              "shown_with" => shown_with }
    assert_predicate build_template { |fields| fields << field }, :valid?

    [{ "field" => "level", "values" => ["Guerrier"] }, { "field" => "class", "values" => ["Mage"] },
     { "field" => "class", "values" => [] }, { "field" => "class" }, "class"].each do |wrong|
      assert_error build_template { |fields| fields << field.merge("shown_with" => wrong) }, :invalid_shown_with
    end
  end

  test "a list that depends on another names its options, for options of that list" do
    template = build_template { |fields| fields << subclass_field }
    assert_predicate template, :valid?

    template = build_template do |fields|
      fields << subclass_field.merge("options_by" => { "Barde" => ["Champion"], "Guerrier" => ["Voleur"] })
    end
    assert_error template, :unknown_parent_option,
                 "Fiche du personnage › Sous-classe\u00A0: «\u00A0options_by\u00A0» cite une option qui n'existe pas " \
                 "dans «\u00A0Classe\u00A0» (Barde)"
    assert_error template, :unknown_option
  end

  test "the settings of a list that depends on another go together, and name fields of the right type" do
    assert_error build_template { |fields| fields << subclass_field.except("options_from") }, :missing_parameter
    assert_error build_template { |fields| fields << subclass_field.except("level_from") }, :missing_parameter
    assert_error build_template { |fields| fields << subclass_field.merge("options_from" => "strength") },
                 :wrong_reference
  end

  test "a subclass may give hit points per level, always prepared spells and named features" do
    effects = { "hit_points_per_level" => 1, "always_prepared_spells" => { "3" => ["bless"] },
                "features_by_level" => { "3" => [{ "key" => "improved-critical", "name" => "Critique amélioré" }] } }
    template = build_template { |fields| fields << subclass_field.merge("effects" => { "Champion" => effects }) }
    assert_predicate template, :valid?

    effects = { "always_prepared_spells" => { "30" => ["bless"] }, "hit_points_per_level" => "un" }
    template = build_template { |fields| fields << subclass_field.merge("effects" => { "Champion" => effects }) }
    assert_error template, :invalid_level_entries
    assert_error template, :unknown_effect_value
  end

  test "a setting the type needs is asked" do
    template = build_template { |fields| field(fields, "class").delete("options") }

    assert_error template, :missing_parameter
  end

  test "a setting that names a field names one of the right type" do
    template = build_template { |fields| field(fields, "athletics")["based_on"] = "level" }

    assert_error template, :wrong_reference
  end

  test "an unknown rule or modifier is refused" do
    template = build_template do |fields|
      field(fields, "proficiency_bonus")["rule"] = "luck"
      field(fields, "strength")["modifier"] = "double"
    end

    assert_error template, :unknown_rule
    assert_error template, :unknown_modifier
  end

  test "a computing rule gets the settings it reads" do
    template = build_template { |fields| field(fields, "hit_dice").delete("class_from") }

    assert_error template, :missing_parameter,
                 "Fiche du personnage › Dés de vie\u00A0: le réglage « class_from » est obligatoire"
  end

  test "every class gives its hit die to the rules that read it" do
    template = build_template { |fields| field(fields, "class")["effects"]["Guerrier"].delete("hit_die") }

    assert_error template, :missing_hit_die
  end

  test "descriptions and effects are given for options of the list" do
    template = build_template { |fields| field(fields, "class")["descriptions"] = { "Barde" => "Musicien" } }

    assert_error template, :unknown_option
  end

  test "a single field receives the damage" do
    template = build_template do |fields|
      fields << { "key" => "shield", "label" => "Bouclier", "type" => "resource", "receives_damage" => true,
                  "section" => "Combat" }
    end

    assert_error template, :several_damage_fields
  end

  test "a field goes to places of the game room it knows, and a single field to the gold box" do
    template = build_template do |fields|
      field(fields, "class")["game_room"] = %w[subtitle]
      field(fields, "athletics").merge!("game_room" => %w[fighter_stat], "passive_base" => 10)
      field(fields, "hp")["game_room"] = %w[defense]
    end

    assert template.valid?, template.errors.full_messages.to_sentence

    field(template.character_fields["fields"], "level")["game_room"] = %w[defense sidebar]

    assert_error template, :several_fields_in_place,
                 "Fiche du personnage\u00a0: un seul champ peut s'afficher dans la case dorée à côté du nom"
    assert_error template, :unknown_parameter_value
  end

  test "only a bonus has a passive score" do
    template = build_template { |fields| field(fields, "level")["passive_base"] = 10 }

    assert_error template, :unknown_parameter
  end

  test "an unknown effect is refused" do
    template = build_template { |fields| class_effects(fields)["flight"] = true }

    assert_error template, :unknown_effect
  end

  test "an effect names fields of the right type, and fields that exist" do
    template = build_template do |fields|
      class_effects(fields)["proficient"] = ["strength"]
      class_effects(fields)["set"] = { "wings" => 2 }
    end

    assert_error template, :wrong_effect_target
    assert_error template, :unknown_effect_target
  end

  test "the unarmored defense names an ability" do
    template = build_template { |fields| class_effects(fields)["unarmored_defense"] = "athletics" }

    assert_error template, :wrong_effect_target
  end

  test "a spellcasting gives a number per level and a known change of spells" do
    template = build_template do |fields|
      spellcasting = class_effects(fields)["spellcasting"]
      spellcasting["cantrips"] = [2, 2, 3]
      spellcasting["prepared_changes"] = "every_morning"
    end

    assert_error template, :invalid_level_table
    assert_error template, :unknown_effect_value
  end

  test "a group of spells has a key in snake_case, a label, its count, its levels and known settings" do
    groups = [
      { "key" => "Mineurs", "label" => "", "min_level" => 0, "color" => "red", "changes" => "every_morning" },
      { "key" => "Mineurs", "label" => "Encore", "min_level" => 0, "max_level" => 0, "count_from" => "cantrips" }
    ]
    template = build_template(spell_groups: groups)

    assert_error template, :invalid_spell_group_key
    assert_error template, :invalid_spell_group_label
    assert_error template, :unknown_spell_group_parameter
    assert_error template, :missing_spell_group_parameter
    assert_error template, :unknown_spell_group_changes
    assert_error template, :duplicate_spell_group
  end

  test "every class that casts spells has the tables its groups read" do
    template = build_template { |fields| class_effects(fields)["spellcasting"].delete("max_spell_level") }

    assert_error template, :missing_spell_table,
                 "Fiche du personnage › Classe › Guerrier\u00A0: la table «\u00A0max_spell_level\u00A0» des sorts " \
                 "manque, le groupe «\u00A0Sorts préparés\u00A0» la lit"
  end

  test "a spell slot table gives a list of whole numbers for each of the 20 levels" do
    template = build_template { |fields| class_effects(fields)["spellcasting"]["slots"] = [[2], [3, -1]] }

    assert_error template, :invalid_slot_table
  end

  test "the spell slots have a label, their table and known settings" do
    template = build_template(spell_slots: { "label" => "", "color" => "red" })

    assert_error template, :invalid_spell_slots_label
    assert_error template, :unknown_spell_slots_parameter
    assert_error template, :missing_spell_slots_parameter
  end

  test "every class that casts spells has the slot table, and a label of one line of its own" do
    template = build_template do |fields|
      spellcasting = class_effects(fields)["spellcasting"]
      spellcasting.delete("slots")
      spellcasting["slots_label"] = "Faveurs\ndu dieu"
    end

    assert_error template, :missing_slot_table,
                 "Fiche du personnage › Classe › Guerrier\u00A0: la table «\u00A0slots\u00A0» des emplacements " \
                 "de sorts manque"
    assert_error template, :invalid_class_slots_label
  end

  test "the multiclass table gives a list of whole numbers for each of the 20 levels" do
    template = build_template
    template.character_fields["spell_slots"]["multiclass_table"] = Array.new(20) { [2] }
    assert_predicate template, :valid?

    template.character_fields["spell_slots"]["multiclass_table"] = [[2]]
    assert_error template, :invalid_multiclass_slot_table
  end

  test "a template without spell slots needs no slot table" do
    template = build_template(spell_slots: nil) { |fields| class_effects(fields)["spellcasting"].delete("slots") }

    assert_predicate template, :valid?
  end

  test "a template without groups of spells needs no spell table" do
    assert_predicate build_template(spell_groups: []), :valid?
  end

  test "the conditions have a unique key, a label, a short text and a number of levels, nothing else" do
    template = with_conditions([
                                 { "key" => "poisoned", "label" => "Empoisonné", "description" => "Désavantage." },
                                 { "key" => "poisoned", "label" => "Empoisonné bis" },
                                 { "key" => "À terre", "label" => "À terre" },
                                 { "key" => "dazed", "label" => "", "color" => "green" },
                                 { "key" => "tired", "label" => "Fatigué", "levels" => 1, "description" => "x" * 501 }
                               ])

    assert_error template, :duplicate_condition, "L'état « poisoned » est déclaré deux fois"
    assert_error template, :invalid_condition_key
    assert_error template, :invalid_condition_label
    assert_error template, :unknown_condition_parameter
    assert_error template, :invalid_condition_levels,
                 "L'état « Fatigué » : le nombre de niveaux doit être un nombre entier de 2 à 20"
    assert_error template, :invalid_condition_description
  end

  test "the attack modes of a condition name modes of the dice of the template and an ability of the sheet" do
    modes = { "attacking" => "disadvantage", "attacking_ability" => "strength", "attacked_from_afar" => "disadvantage" }
    template = with_conditions([{ "key" => "prone", "label" => "À terre", "attack_modes" => modes }])
    template.character_fields["dice_rolls"] = { "modes" => [{ "key" => "disadvantage", "label" => "Désavantage",
                                                              "dice" => 2, "keep" => "lowest" }] }
    assert_predicate template, :valid?

    [{ "attacked" => "advantage" }, modes.merge("attacking_ability" => "level"), { "flying" => "disadvantage" }, {},
     "disadvantage"].each do |refused|
      template.character_fields["conditions"].first["attack_modes"] = refused
      assert_error template, :invalid_condition_attack_modes
    end
  end

  test "a condition taken with a feature names it by its key, and ends at the start of the turn or never" do
    reckless = { "key" => "reckless", "label" => "Téméraire", "taken_with_feature" => "barbarian-reckless-attack",
                 "ends_at_turn_start" => true }
    assert_predicate with_conditions([reckless]), :valid?

    [{ "taken_with_feature" => "" }, { "taken_with_feature" => 3 }, { "ends_at_turn_start" => "oui" },
     { "ends_at_turn_start" => false }].each do |refused|
      assert_error with_conditions([reckless.merge(refused)]), :invalid_condition_turn_rules
    end
  end

  test "a condition with a source says when its attack mode counts, and its levels what they take" do
    frightened = { "key" => "frightened", "label" => "Effrayé", "has_source" => true,
                   "attack_modes" => { "attacking" => "disadvantage", "attacking_when" => "source_in_sight" } }
    exhaustion = { "key" => "exhaustion", "label" => "Épuisement", "levels" => 6,
                   "per_level" => { "d20_penalty" => 2, "speed_penalty" => 1.5 } }
    invisible = { "key" => "invisible", "label" => "Invisible", "unseen" => true }
    template = with_conditions([frightened, exhaustion, invisible])
    template.character_fields["dice_rolls"] = { "modes" => [{ "key" => "disadvantage", "label" => "Désavantage",
                                                              "dice" => 2, "keep" => "lowest" }] }
    assert_predicate template, :valid?

    refusals = [[frightened.merge("has_source" => "oui"), :invalid_condition_flags],
                [frightened.except("has_source"), :invalid_condition_attacking_when],
                [frightened.deep_merge("attack_modes" => { "attacking_when" => "always" }),
                 :invalid_condition_attacking_when],
                [exhaustion.except("levels"), :invalid_condition_per_level],
                [exhaustion.merge("per_level" => { "d20_penalty" => -2 }), :invalid_condition_per_level],
                [exhaustion.merge("per_level" => { "hit_points" => 1 }), :invalid_condition_per_level]]
    refusals.each do |condition, error|
      template.character_fields["conditions"] = [condition]
      assert_error template, error
    end
  end

  test "the unarmed strike has a name, a damage from 0 and a type of damage" do
    strike = { "name" => "Frappe à mains nues", "damage" => 1, "damage_type" => "bludgeoning" }
    attacks = { "melee_ability" => "strength", "ranged_ability" => "strength", "unarmed_strike" => strike }
    assert_predicate template_with_weapon_attacks(attacks), :valid?

    [strike.merge("damage" => -1), strike.merge("damage" => "1"), strike.except("name"), strike.merge("reach" => 1),
     "Frappe"].each do |refused|
      assert_error template_with_weapon_attacks(attacks.merge("unarmed_strike" => refused)),
                   :invalid_weapon_attacks_unarmed_strike
    end
  end

  test "the length of a cell is a positive number with a short unit, nothing else; a template may say none" do
    assert_predicate with_grid({ "cell_length" => 1.5, "unit" => "m" }), :valid?
    assert_predicate with_grid(nil), :valid?
    refused = [{ "cell_length" => 0, "unit" => "m" }, { "cell_length" => "1,5", "unit" => "m" },
               { "cell_length" => 5, "unit" => "" }, { "cell_length" => 5, "unit" => "f" * 11 },
               { "cell_length" => 5, "unit" => "ft", "squares" => true }, [1.5, "m"]]
    refused.each { |grid| assert_error with_grid(grid), :invalid_grid }
  end

  test "the grid may name the speed of a character and of an NPC, each a number field of its sheet" do
    grid = { "cell_length" => 1.5, "unit" => "m" }
    assert_predicate with_grid_and_speeds(grid.merge("speed_from" => "speed")), :valid?
    assert_predicate with_grid_and_speeds(grid.merge("speed_from" => "speed", "npc_speed_from" => "speed")), :valid?

    template = with_grid_and_speeds(grid.merge("speed_from" => "hp", "npc_speed_from" => "senses"))
    assert_error template, :invalid_grid_speed_field,
                 "La vitesse de la grille : Fiche du personnage n'a pas de champ nombre « hp »"
    assert_error with_grid_and_speeds(grid.merge("npc_speed_from" => "flight")), :invalid_grid_speed_field
  end

  test "the events of the maps have a unique key, a label and a rule, nothing else; a template may have none" do
    template = with_map_events([
                                 { "key" => "hidden_pit", "label" => "Fosse cachée", "description" => "1d6." },
                                 { "key" => "hidden_pit", "label" => "Fosse bis" },
                                 { "key" => "Fosse", "label" => "Fosse" },
                                 { "key" => "net", "label" => "", "damage" => "1d6" },
                                 { "key" => "dart", "label" => "Fléchette", "description" => "x" * 801 }
                               ])

    assert_error template, :duplicate_map_event, "L'événement de carte « hidden_pit » est déclaré deux fois"
    assert_error template, :invalid_map_event_key
    assert_error template, :invalid_map_event_label
    assert_error template, :unknown_map_event_parameter
    assert_error template, :invalid_map_event_description
    assert_error with_map_events({ "hidden_pit" => "Fosse" }), :invalid_map_events
    assert_predicate with_map_events([{ "key" => "hidden_pit", "label" => "Fosse cachée" }]), :valid?
    assert_predicate with_map_events([{ "key" => "hidden_pit", "label" => "Fosse cachée", "fall" => true }]), :valid?
    assert_error with_map_events([{ "key" => "hidden_pit", "label" => "Fosse cachée", "fall" => "oui" }]),
                 :invalid_map_event_fall
  end

  test "the conditions are a list of conditions; a template may have none" do
    assert_error with_conditions({ "poisoned" => "Empoisonné" }), :invalid_conditions
    assert_predicate with_conditions([{ "key" => "exhaustion", "label" => "Épuisement", "levels" => 6 }]), :valid?
    assert_predicate build_template, :valid?
  end

  test "the encounter budget reads a list of the NPCs, its experience points and a line per level" do
    encounters = { "label" => "Rencontre", "rating_from" => "challenge", "xp_by_rating" => { "1" => 200 },
                   "difficulties" => [{ "key" => "low", "label" => "Faible" }], "budget_by_level" => [[50]] * 20 }
    assert_predicate with_encounters(encounters), :valid?

    assert_error with_encounters(encounters.merge("rating_from" => "size")), :invalid_encounters_rating
    assert_error with_encounters(encounters.merge("xp_by_rating" => { "99" => 200 })), :invalid_encounters_xp
    assert_error with_encounters(encounters.merge("budget_by_level" => [[50, 75]] * 20)), :invalid_encounters_budget
    assert_error with_encounters(encounters.merge("difficulties" => [])), :invalid_encounters_difficulties
    assert_error with_encounters(encounters.merge("color" => "red")), :unknown_encounters_parameter
  end

  test "the attack of a weapon given to a creature reads two abilities of the NPCs and a bonus by challenge rating" do
    attacks = { "melee_ability" => "strength", "ranged_ability" => "dexterity", "proficiency_from" => "challenge",
                "proficiency_by_rating" => { "0" => 2, "1" => 2, "2" => 2 } }
    assert_predicate with_creature_weapon_attacks(attacks), :valid?

    assert_error with_creature_weapon_attacks(attacks.merge("melee_ability" => "challenge")),
                 :invalid_creature_weapon_attacks_ability
    assert_error with_creature_weapon_attacks(attacks.merge("proficiency_from" => "strength")),
                 :invalid_creature_weapon_attacks_rating
    assert_error with_creature_weapon_attacks(attacks.merge("proficiency_by_rating" => { "99" => 2 })),
                 :invalid_creature_weapon_attacks_proficiency
    assert_error with_creature_weapon_attacks(attacks.merge("proficiency_by_rating" => { "1" => 21 })),
                 :invalid_creature_weapon_attacks_proficiency
    assert_error with_creature_weapon_attacks(attacks.merge("color" => "red")),
                 :unknown_creature_weapon_attacks_parameter
    assert_error with_creature_weapon_attacks("strength"), :invalid_creature_weapon_attacks
  end

  test "the rule sheets have a unique key, a label and entries with a title and a short text" do
    travel = { "key" => "travel", "label" => "Voyage", "entries" => [{ "title" => "Rythme", "text" => "Rapide…" }] }
    assert_predicate with_rule_sheets([travel]), :valid?

    traps = { "key" => "Pièges", "label" => "Pièges", "entries" => [{ "title" => "x" }], "color" => "red" }
    fear = { "key" => "fear", "label" => "Peur", "entries" => [{ "title" => "Peur", "text" => "x" * 801 }] }
    template = with_rule_sheets([travel, travel, traps, fear])
    assert_error template, :duplicate_rule_sheet
    assert_error template, :invalid_rule_sheet_key
    assert_error template, :unknown_rule_sheet_parameter
    assert_error template, :invalid_rule_sheet_entries
    assert_error with_rule_sheets({ "travel" => "x" }), :invalid_rule_sheets
    assert_predicate with_rule_sheets([travel.merge("players" => true)]), :valid?
    assert_error with_rule_sheets([travel.merge("players" => "oui")]), :invalid_rule_sheet_players
  end

  test "the price lists have a unique key, a label and lines with a label, a price and a short note" do
    inn = { "key" => "inn", "label" => "Auberge", "lines" => [{ "label" => "Modeste", "price" => "5 pa" }] }
    assert_predicate with_price_lists([inn]), :valid?

    template = with_price_lists([inn, inn.merge("label" => "Auberge bis"),
                                 { "key" => "Repas", "label" => "Repas", "lines" => [], "color" => "green" },
                                 { "key" => "meals", "label" => "Repas", "lines" => [{ "label" => "Riche" }] }])
    assert_error template, :duplicate_price_list
    assert_error template, :invalid_price_list_key
    assert_error template, :unknown_price_list_parameter
    assert_error template, :invalid_price_lines, "La liste de prix « Repas » : il faut des lignes, chacune avec un " \
                                                 "libellé, un prix et, au besoin, une note courte"
    assert_error with_price_lists({ "inn" => "5 pa" }), :invalid_price_lists
  end

  test "the curse of an item is held by a text field of the items" do
    template = build_template
    template.character_fields["attunement"] = { "limit" => 3, "curse_from" => "group" }
    assert_error template, :invalid_curse_field
    template.item_fields["fields"] << { "key" => "curse", "label" => "Malédiction", "type" => "text" }
    template.character_fields["attunement"]["curse_from"] = "curse"
    assert_predicate template, :valid?
  end

  test "the encumbrance names the Strength, the speed, the weight of the items and its sizes" do
    template = template_with_encumbrance
    assert template.valid?, -> { template.errors.full_messages.join(", ") }

    { "strength_from" => "level", "speed_from" => "strength", "weight_from" => "group", "per_strength" => 0,
      "slowed_speed" => -1, "unit" => "" }.each do |parameter, wrong|
      broken = template_with_encumbrance
      broken.character_fields["encumbrance"][parameter] = wrong
      assert_error broken, :invalid_encumbrance
    end
    unknown_size = template_with_encumbrance
    unknown_size.character_fields["encumbrance"]["by_size"] = { "Gigantesque" => 8 }
    assert_error unknown_size, :invalid_encumbrance
    no_size_list = template_with_encumbrance
    no_size_list.character_fields["encumbrance"].delete("size_from")
    assert_error no_size_list, :invalid_encumbrance
  end

  test "the progression by experience names its points in the words of the game, the milestones nothing" do
    template = build_template
    template.character_fields["progression_methods"] = [
      { "type" => "experience", "label" => "Points d'expérience", "points_label" => "Points d'expérience" },
      { "type" => "milestones", "label" => "Étapes de l'histoire" }
    ]
    assert template.valid?, -> { template.errors.full_messages.join(", ") }

    template.character_fields["progression_methods"].first["points_label"] = " "
    assert_error template, :invalid_points_label
    template.character_fields["progression_methods"].first.delete("points_label")
    assert_error template, :missing_rule_method_parameter
    template.character_fields["progression_methods"].last["points_label"] = "XP"
    assert_error template, :unknown_rule_method_parameter
  end

  test "multiclassing names the class list, and each class says what it asks" do
    template = build_template
    template.character_fields["multiclassing"] = { "class_from" => "class", "label" => "Multiclassage", "help" => "13." }
    assert_predicate template, :valid?

    template.character_fields["multiclassing"]["class_from"] = "level"
    assert_error template, :invalid_multiclassing
    template = build_template { |fields| fields.first["effects"]["Guerrier"]["multiclass"] = { "requires" => { "abilities" => ["luck"], "minimum" => 13 } } }
    assert_error template, :wrong_effect_target
    template = build_template { |fields| fields.first["effects"]["Guerrier"]["multiclass"] = { "requires" => { "minimum" => 13 } } }
    assert_error template, :unknown_effect_value
    requires = { "abilities" => ["strength"], "minimum" => 13 }
    template = build_template { |fields| fields.first["effects"]["Guerrier"]["multiclass"] = { "requires" => requires, "caster_level_divisor" => 0 } }
    assert_error template, :unknown_effect_value
    template = build_template { |fields| fields.first["effects"]["Guerrier"]["multiclass"] = { "requires" => requires, "caster_level_divisor" => 2 } }
    assert_predicate template, :valid?
  end

  test "the Martial Arts name an ability, their weapons and a die by level" do
    martial_arts = { "weapons" => ["simple-weapons"], "ability" => "strength", "dice" => [6] * 20 }
    assert_predicate with_martial_arts(martial_arts), :valid?

    assert_error with_martial_arts(martial_arts.merge("ability" => "level")), :wrong_effect_target
    assert_error with_martial_arts(martial_arts.merge("dice" => [6] * 19)), :unknown_effect_value
    assert_error with_martial_arts(martial_arts.merge("dice" => [7] * 20)), :unknown_effect_value
    assert_error with_martial_arts(martial_arts.merge("weapons" => [])), :unknown_effect_value
  end

  test "a sentient item declares its abilities and the tables of its traits" do
    assert_predicate with_sentient_items(sentient_items), :valid?

    template = with_sentient_items(sentient_items.merge(
      "abilities" => { "keys" => ["luck"], "dice" => 4, "sides" => 6, "keep_highest" => 3 },
      "traits" => [{ "key" => "purpose", "label" => "But", "die" => 10, "entries" => [{ "up_to" => 9, "label" => "Fléau" }] },
                   { "key" => "purpose", "label" => "But", "die" => 4, "entries" => [{ "up_to" => 4, "label" => "Fléau" }] }]
    ))
    assert_error template, :unknown_sentient_ability
    assert_error template, :invalid_sentient_trait_entries
    assert_error template, :duplicate_sentient_trait
    assert_error with_sentient_items(sentient_items.merge("abilities" => { "keys" => ["strength"], "dice" => 2,
                                                                           "sides" => 6, "keep_highest" => 3 })),
                 :invalid_sentient_abilities
    assert_error with_sentient_items(sentient_items.merge("color" => "gold")), :invalid_sentient_items
  end

  test "the dice declare their modes, the die they apply to and their initiative" do
    assert_predicate with_dice_rolls(DICE_ROLLS), :valid?
    assert_predicate with_dice_rolls({ "initiative" => { "label" => "Initiative", "sides" => 20 } }), :valid?
  end

  test "a dice mode has a key, a label, a short help, 2 to 5 dice and keeps the highest or the lowest" do
    modes = [
      { "key" => "advantage", "label" => "Avantage", "dice" => 2, "keep" => "highest" },
      { "key" => "advantage", "label" => "Encore", "dice" => 2, "keep" => "highest" },
      { "key" => "Lucky", "label" => "", "help" => "x" * 201, "dice" => 1, "keep" => "best", "bonus" => 1 }
    ]
    template = with_dice_rolls(DICE_ROLLS.merge("modes" => modes))

    assert_error template, :duplicate_dice_roll_mode, "Le mode de dés « advantage » est déclaré deux fois"
    assert_error template, :invalid_dice_roll_mode_key
    assert_error template, :invalid_dice_roll_mode_label
    assert_error template, :invalid_dice_roll_mode_help
    assert_error template, :unknown_dice_roll_mode_parameter
    assert_error template, :invalid_dice_roll_mode,
                 "Le mode de dés « Lucky » : il lance de 2 à 5 dés et garde le meilleur (highest) ou le pire (lowest)"
  end

  test "the initiative rolls a die the roller knows" do
    template = with_dice_rolls(DICE_ROLLS.merge("initiative" => DICE_ROLLS["initiative"].merge("sides" => "d20")))

    assert_error template, :invalid_initiative_sides
  end

  test "the initiative adds a field that gives a number, on the sheet and on the sheet of an NPC" do
    template = with_dice_rolls(DICE_ROLLS.merge("initiative" => DICE_ROLLS["initiative"].merge(
      "modifier_from" => "hp", "npc_modifier_from" => "speed", "dice" => 1
    )))

    assert_error template, :invalid_initiative_field,
                 "L'initiative : Fiche du personnage n'a pas de champ « hp » qui donne un nombre " \
                 "(nombre, valeur calculée ou caractéristique)"
    assert_error template, :unknown_initiative_parameter
  end

  test "the checks roll a die the roller knows, and nothing else" do
    assert_predicate with_dice_rolls(DICE_ROLLS.merge("checks" => { "sides" => 20 })), :valid?

    template = with_dice_rolls(DICE_ROLLS.merge("checks" => { "sides" => 7, "critical" => 20 }))

    assert_error template, :invalid_checks_sides
    assert_error template, :unknown_checks_parameter, "Les tests : le réglage « critical » est inconnu"
    assert_error with_dice_rolls(DICE_ROLLS.merge("checks" => 20)), :invalid_checks_roll
  end

  test "the damage of a save a feature changes names a field, its features and shares of 0, 0.5 or 1" do
    evasion = { "field" => "proficiency_bonus", "with_feature" => ["rogue-evasion"], "on_success" => 0,
                "on_failure" => 0.5 }
    assert_predicate with_dice_rolls(DICE_ROLLS.merge("save_damage" => [evasion])), :valid?

    assert_error with_dice_rolls(DICE_ROLLS.merge("save_damage" => [evasion.merge("field" => "nothing")])),
                 :invalid_save_damage_rule
    assert_error with_dice_rolls(DICE_ROLLS.merge("save_damage" => [evasion.merge("on_failure" => 0.3)])),
                 :invalid_save_damage_rule
    assert_error with_dice_rolls(DICE_ROLLS.merge("save_damage" => [evasion.merge("with_feature" => [])])),
                 :invalid_save_damage_rule
    assert_error with_dice_rolls(DICE_ROLLS.merge("save_damage" => [evasion.merge("dice" => 2)])),
                 :unknown_save_damage_parameter
    assert_error with_dice_rolls(DICE_ROLLS.merge("save_damage" => evasion)), :invalid_save_damage
  end

  test "the dice refuse an unknown setting and a value of the wrong shape" do
    assert_error with_dice_rolls(DICE_ROLLS.merge("critical" => 20)), :unknown_dice_rolls_parameter
    assert_error with_dice_rolls([]), :invalid_dice_rolls
    assert_error with_dice_rolls(DICE_ROLLS.merge("modes" => "advantage")), :invalid_dice_roll_modes
    assert_error with_dice_rolls(DICE_ROLLS.merge("initiative" => "d20")), :invalid_initiative_roll
  end

  test "the actions of a turn: a key and a label each, once each" do
    action = { "key" => "action", "label" => "Action" }
    assert_predicate with_turn_actions([action, { "key" => "reaction", "label" => "Réaction" }]), :valid?

    assert_error with_turn_actions([]), :invalid_turn_actions
    assert_error with_turn_actions("action"), :invalid_turn_actions
    assert_error with_turn_actions([action, action]), :duplicate_turn_action,
                 "Les actions d'un tour : la clé « action » est employée deux fois"
    assert_error with_turn_actions([action.merge("cost" => 1)]), :unknown_turn_action_parameter
    assert_error with_turn_actions([{ "key" => "Action", "label" => "Action" }]), :invalid_turn_action_key
    assert_error with_turn_actions([{ "key" => "action", "label" => "" }]), :invalid_turn_action_label
  end

  test "the short word of an action of a turn is optional and fits on the line of the turn card" do
    short = { "key" => "bonus_action", "label" => "Action bonus", "short" => "Bonus" }

    assert_predicate with_turn_actions([short]), :valid?
    assert_error with_turn_actions([short.merge("short" => "Une action bonus trop longue")]), :invalid_turn_action_short
    assert_error with_turn_actions([short.merge("short" => "")]), :invalid_turn_action_short
  end

  test "the starting equipment has one letter per option, each line an item or a known group" do
    template = build_template do |fields|
      class_effects(fields)["starting_equipment"]["options"] = [
        { "key" => "a", "items" => [{ "key" => "dagger", "choose" => ["weapon"] }] },
        { "key" => "a", "items" => [{ "choose" => ["vehicle"] }] }
      ]
    end

    assert_error template, :duplicate_equipment_option
    assert_error template, :invalid_equipment_line
    assert_error template, :unknown_item_group
  end

  test "a step names sections that exist, known settings and a known effect" do
    template = build_template(steps: [
                                { "key" => "identity", "label" => "Personnage", "sections" => %w[Identité Combats],
                                  "asks_name" => true, "only_with_effect" => "flight", "color" => "red" },
                                { "key" => "identity", "label" => "Encore", "sections" => %w[Caractéristiques Combat] }
                              ])

    assert_error template, :unknown_section, "L'étape « Personnage » cite une section qui n'existe pas\u00A0: Combats"
    assert_error template, :unknown_step_parameter
    assert_error template, :unknown_step_effect
    assert_error template, :duplicate_step
  end

  test "every field asked at creation is in a step, and one step asks the name" do
    template = build_template(steps: [{ "key" => "identity", "label" => "Personnage", "sections" => ["Identité"] }])

    assert_error template, :field_without_step
    assert_error template, :name_step_count
  end

  test "the ready-made items only fill fields of the item sheet" do
    template = build_template
    template.preset_items = [{ "name" => "Dague", "properties" => { "sharpness" => 3 } }]

    assert_error template, :unknown_item_property
  end

  # The labels are the words of the template, only the rest of the message follows the page
  test "the messages are in the language of the page" do
    template = build_template { |fields| field(fields, "proficiency_bonus")["rule"] = "luck" }

    I18n.with_locale(:en) do
      template.validate
      assert_includes template.errors.full_messages,
                      "Character sheet › Bonus de maîtrise: the computing rule “luck” is unknown"
    end
  end

  test "the ways to get the scores are of a known type, used once, with their settings" do
    roll = { "type" => "roll", "label" => "Lancer de dés", "dice" => 4, "sides" => 6, "keep_highest" => 3 }
    array = { "type" => "standard_array", "label" => "Tableau standard", "values" => [15] }
    point_buy = { "type" => "point_buy", "label" => "Achat de points", "points" => 27, "costs" => { "8" => 0 } }
    assert_predicate with_ability_methods([roll, array, point_buy]), :valid?

    assert_error with_ability_methods([roll.merge("type" => "rolls")]), :unknown_rule_method
    assert_error with_ability_methods([roll, roll]), :duplicate_rule_method
    assert_error with_ability_methods([roll.merge("label" => "")]), :invalid_rule_method_label
    assert_error with_ability_methods([roll.merge("faces" => 6)]), :unknown_rule_method_parameter
    assert_error with_ability_methods([roll.except("sides")]), :missing_rule_method_parameter
    assert_error with_ability_methods([roll.merge("keep_highest" => 5)]), :invalid_ability_method_dice
    assert_error with_ability_methods([array.merge("values" => [15, 14])]), :invalid_standard_array,
                 "La méthode « Tableau standard » : il faut une valeur par caractéristique (1 en tout), des nombres entiers positifs"
    assert_error with_ability_methods([point_buy.merge("costs" => { "huit" => 0 })]), :invalid_point_buy
  end

  private

  # The template given to the block (its character fields) can be changed before it is built
  def with_ability_methods(methods)
    build_template.tap { |template| template.character_fields["ability_methods"] = methods }
  end

  # The NPCs have a challenge rating (a list) and a size (a text)
  def with_encounters(encounters)
    build_template.tap do |template|
      template.npc_fields = { "fields" => [
        { "key" => "challenge", "label" => "FP", "type" => "choice", "options" => %w[0 1 2] },
        { "key" => "size", "label" => "Taille", "type" => "text" }
      ] }
      template.character_fields["encounters"] = encounters
    end
  end

  def with_creature_weapon_attacks(attacks)
    build_template.tap do |template|
      template.npc_fields = { "fields" => [
        { "key" => "challenge", "label" => "FP", "type" => "choice", "options" => %w[0 1 2] },
        { "key" => "strength", "label" => "Force", "type" => "ability", "modifier" => "half_above_ten" },
        { "key" => "dexterity", "label" => "Dextérité", "type" => "ability", "modifier" => "half_above_ten" }
      ] }
      template.character_fields["creature_weapon_attacks"] = attacks
    end
  end

  def with_rule_sheets(sheets)
    build_template.tap { |template| template.character_fields["rule_sheets"] = sheets }
  end

  def with_turn_actions(turn_actions)
    build_template.tap { |template| template.character_fields["turn_actions"] = turn_actions }
  end

  def with_grid(grid)
    build_template.tap { |template| template.character_fields["grid"] = grid }
  end

  # A speed on the sheet and on the sheet of an NPC, and a text beside it on the NPC's
  def with_grid_and_speeds(grid)
    template = build_template do |fields|
      fields << { "key" => "speed", "label" => "Vitesse", "type" => "number", "section" => "Identité" }
    end
    template.npc_fields = { "fields" => [{ "key" => "speed", "label" => "Vitesse", "type" => "number" },
                                         { "key" => "senses", "label" => "Sens", "type" => "text" }] }
    template.character_fields["grid"] = grid
    template
  end

  def with_sentient_items(declaration)
    build_template.tap { |template| template.character_fields["sentient_items"] = declaration }
  end

  def sentient_items
    { "label" => "Objet conscient", "excluded_categories" => ["Potion"],
      "abilities" => { "keys" => ["strength"], "dice" => 4, "sides" => 6, "keep_highest" => 3 },
      "traits" => [{ "key" => "purpose", "label" => "But", "die" => 2,
                     "entries" => [{ "up_to" => 1, "label" => "Fléau", "help" => "Il veut détruire." },
                                   { "up_to" => 2, "label" => "Templier" }] }] }
  end

  def with_price_lists(lists)
    build_template.tap { |template| template.character_fields["price_lists"] = lists }
  end

  def with_map_events(events)
    build_template.tap { |template| template.character_fields["map_events"] = events }
  end

  def with_conditions(conditions)
    build_template.tap { |template| template.character_fields["conditions"] = conditions }
  end

  # The NPCs have a Dexterity, the initiative of their rolls
  def with_dice_rolls(dice_rolls)
    build_template.tap do |template|
      template.character_fields["dice_rolls"] = dice_rolls
      template.npc_fields = { "fields" => [{ "key" => "dexterity", "label" => "Dextérité", "type" => "ability",
                                             "modifier" => "half_above_ten" },
                                           { "key" => "speed", "label" => "Vitesse", "type" => "text" }] }
    end
  end

  def build_template(steps: DEFAULT_STEPS, spell_groups: EquipmentSpellsTemplateBuilder::SPELL_GROUPS,
                     spell_slots: EquipmentSpellsTemplateBuilder::SPELL_SLOTS)
    fields = character_fields
    yield fields if block_given?
    SheetTemplate.new(
      name: "Petit jeu", locale: "fr",
      character_fields: { "fields" => fields, "creation_steps" => steps.map(&:dup),
                          "spell_groups" => spell_groups.map(&:dup),
                          "spell_slots" => spell_slots&.dup }.compact,
      item_fields: { "fields" => [{ "key" => "group", "label" => "Groupe", "type" => "choice",
                                    "options" => ["weapon"] }] }
    )
  end

  ENCUMBRANCE = {
    "label" => "Encombrement", "help" => "Force × 7,5 kg.", "strength_from" => "strength", "per_strength" => 7.5,
    "unit" => "kg", "size_from" => "size", "by_size" => { "Petite" => 1 }, "weight_from" => "weight",
    "speed_from" => "speed", "slowed_speed" => 1.5
  }.freeze

  def template_with_encumbrance
    template = build_template do |fields|
      fields << { "key" => "size", "label" => "Taille", "type" => "choice", "options" => %w[Petite Moyenne],
                  "section" => "Identité" }
      fields << { "key" => "speed", "label" => "Vitesse", "type" => "number", "section" => "Identité" }
    end
    template.item_fields["fields"] << { "key" => "weight", "label" => "Poids", "type" => "number" }
    template.character_fields["encumbrance"] = ENCUMBRANCE.deep_dup
    template
  end

  def template_with_weapon_attacks(attacks)
    build_template.tap { |template| template.character_fields["weapon_attacks"] = attacks }
  end

  def character_fields
    [
      { "key" => "class", "label" => "Classe", "type" => "choice", "section" => "Identité", "options" => ["Guerrier"],
        "effects" => { "Guerrier" => guerrier_effects } },
      { "key" => "strength", "label" => "Force", "type" => "ability", "modifier" => "half_above_ten",
        "section" => "Caractéristiques" },
      { "key" => "level", "label" => "Niveau", "type" => "number", "min" => 1, "max" => 20,
        "from_table" => "starting_level", "section" => "Combat" },
      { "key" => "proficiency_bonus", "label" => "Bonus de maîtrise", "type" => "computed",
        "rule" => "proficiency_by_level", "level_from" => "level", "section" => "Combat" },
      { "key" => "hit_dice", "label" => "Dés de vie", "type" => "computed", "rule" => "hit_dice_by_class",
        "level_from" => "level", "class_from" => "class", "section" => "Combat" },
      { "key" => "athletics", "label" => "Athlétisme", "type" => "bonus", "based_on" => "strength",
        "proficiency" => "proficiency_bonus", "section" => "Caractéristiques" },
      { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
        "section" => "Combat" }
    ]
  end

  def guerrier_effects
    { "hit_die" => 10, "proficient" => ["athletics"],
      "spellcasting" => { "ability" => "strength", "cantrips" => [0] * 20, "prepared" => [0] * 20,
                          "max_spell_level" => [0] * 20, "prepared_changes" => "long_rest",
                          "slots" => [[]] * 20 },
      "starting_equipment" => { "options" => [{ "key" => "a", "items" => [{ "choose" => ["weapon"] }] },
                                              { "key" => "b", "gold" => 50 }] } }
  end

  def subclass_field
    { "key" => "subclass", "label" => "Sous-classe", "type" => "choice", "section" => "Identité",
      "options" => ["Champion"], "options_from" => "class", "options_by" => { "Guerrier" => ["Champion"] },
      "from_level" => 3, "level_from" => "level" }
  end

  def field(fields, key)
    fields.find { |candidate| candidate["key"] == key }
  end

  def class_effects(fields)
    field(fields, "class")["effects"]["Guerrier"]
  end

  # The error is there, under its type; and its message in French, when one is given
  def assert_error(template, error_type, message = nil)
    I18n.with_locale(:fr) do
      template.validate
      assert template.errors.of_kind?(:base, error_type), "#{error_type} expected, got #{template.errors.details}"
      assert_includes template.errors.full_messages, message if message
    end
  end

  def with_martial_arts(martial_arts)
    build_template { |fields| fields.first["effects"]["Guerrier"]["martial_arts"] = martial_arts }
  end
end
