import { Controller } from "@hotwired/stimulus"

// The row of the order of a player (game_rooms/_player_turn_order), drawn once for all the players
// (TurnByTurns::StripSender): the portrait of the page's own character opens « Ma fiche », the other players' stay
// greyed. The page says whose it is (data-viewer-participation, game_rooms/_player_turn_bottom)
export default class extends Controller {
  connect() {
    const viewer = this.element.closest("[data-viewer-participation]")?.dataset.viewerParticipation
    this.element.querySelectorAll("[data-own-of]").forEach((portrait) => this.mark(portrait, portrait.dataset.ownOf === viewer))
  }

  mark(portrait, own) {
    portrait.disabled = !own
    portrait.setAttribute("aria-label", own ? portrait.dataset.ownLabel : portrait.dataset.otherLabel)
    portrait.title = own ? portrait.dataset.name : portrait.dataset.otherLabel
  }
}
