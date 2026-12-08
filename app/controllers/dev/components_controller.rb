module Dev
  class ComponentsController < ApplicationController
    COLOR_SWATCHES = [
      { name: "page", css_class: "bg-page" },
      { name: "surface", css_class: "bg-surface" },
      { name: "surface-raised", css_class: "bg-surface-raised" },
      { name: "field", css_class: "bg-field" },
      { name: "line", css_class: "bg-line" },
      { name: "primary", css_class: "bg-primary" },
      { name: "primary-soft", css_class: "bg-primary-soft" },
      { name: "logo-bg", css_class: "bg-logo-bg" }
    ].freeze

    ICON_NAMES = %w[sun moon plus link eye eye_off log_out check x chevron_down].freeze

    TURN_VERBS = [
      { label: "Attaquer", icon: "swords" }, { label: "Sorts", icon: "grimoire" },
      { label: "Actions", icon: "sparkles" }, { label: "Objets", icon: "adventurer_pack" }
    ].map { |verb| verb.merge(spec: "turn-card.verb") }.freeze
    # The verbs of the turn card in each of their states, the chosen one pressed, the spent ones disabled
    SEGMENTED_RAILS = [
      { name: "Nothing chosen", buttons: TURN_VERBS },
      { name: "Spells chosen",
        buttons: [TURN_VERBS[0], TURN_VERBS[1].merge(pressed: true, spec: "turn-card.verb-chosen"), *TURN_VERBS[2..]] },
      { name: "Attack spent",
        buttons: [TURN_VERBS[0].merge(disabled: true, spec: "turn-card.verb-spent"), *TURN_VERBS[1..]] }
    ].freeze

    # The longest names of the SRD conditions and sources, to check the line never wraps nor overflows
    CARD_CHIP_ROWS = [
      { name: "Empty", chips: [] },
      { name: "Told by the GM", chips: [{ tone: :told, label: "Empoisonné" }, { tone: :told, label: "À terre" }] },
      { name: "With details", chips: [{ tone: :told, label: "Effrayé", details: "Dragon rouge adulte · 2 tours" },
                                      { tone: :told, label: "Épuisement 3" }] },
      { name: "Held and concentration", chips: [{ tone: :held, label: "Concentration", details: "Mur de force" },
                                                { tone: :held, label: "Rage" }], more: 3 },
      { name: "Full line", chips: [{ tone: :told, label: "Neutralisé" },
                                   { tone: :told, label: "Entravé", details: "Toile" },
                                   { tone: :told, label: "Assourdi", details: "Tonnerre · fin à ce tour" }], more: 12 },
      { name: "Homebrew name", chips: [{ tone: :told, label: "Malédiction du roi-liche oublié des marches du nord" },
                                       { tone: :told, label: "Épuisement 6" }], more: 2 }
    ].freeze

    skip_before_action :authenticate_user!

    def show
      @color_swatches = COLOR_SWATCHES
      @icon_names = ICON_NAMES
      @button_variants = ButtonsHelper::BUTTON_VARIANT_CLASSES.keys
      @demo_user = build_invalid_demo_user
      @segmented_rails = SEGMENTED_RAILS
      @card_chip_rows = CARD_CHIP_ROWS
    end

    private

    # Never saved: only validated, so the gallery can show the error state of the fields
    def build_invalid_demo_user
      User.new(email: "not-an-email").tap(&:validate)
    end
  end
end
