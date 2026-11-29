import { Controller } from "@hotwired/stimulus"

// The panel « Rencontre » of the game master (game_rooms/panels/_encounter): the creatures added, how many of each, their
// experience points added up and the difficulty they make, compared with the budget of each difficulty worked out by
// the server (EncounterBudget). Nothing is saved: a tool to prepare an encounter. When the table reads the board
// (boardEnemies given), the enemies placed on the map of the board come first, counted from the list of the tokens of
// the game master (tokensId), read again after each stream of Turbo (the board replaces that list when a token is
// placed, moved or taken away); those lines have no − nor +, the game master changes the board instead
export default class extends Controller {
  static targets = ["chosen", "empty", "summary", "total", "verdict", "line"]
  static values = {
    difficulties: Array, above: String, difficulty: String, boardEnemies: Object, tokensId: String, onBoard: String
  }

  connect() {
    this.counts = new Map()
    this.boardCounts = new Map()
    this.format = new Intl.NumberFormat(document.documentElement.lang || undefined)
    if (!this.tokensIdValue) return

    this.readBoardAfterStream = (event) => {
      const render = event.detail.render
      event.detail.render = async (stream) => {
        await render(stream)
        this.readBoard()
      }
    }
    document.addEventListener("turbo:before-stream-render", this.readBoardAfterStream)
    this.readBoard()
  }

  disconnect() {
    if (this.readBoardAfterStream) document.removeEventListener("turbo:before-stream-render", this.readBoardAfterStream)
  }

  // The enemies of the table among the tokens of the board, hidden ones included, by their character
  readBoard() {
    const tokens = JSON.parse(document.getElementById(this.tokensIdValue)?.dataset.tokens ?? "[]")
    this.boardCounts = new Map()
    tokens.forEach(({ character_id: characterId }) => {
      const enemy = this.boardEnemiesValue[characterId]
      if (!enemy) return

      const current = this.boardCounts.get(enemy.key) || { name: enemy.name, xp: enemy.xp, count: 0 }
      this.boardCounts.set(enemy.key, { ...current, count: current.count + 1 })
    })
    this.render()
  }

  add(event) {
    const { key, name, xp } = event.currentTarget.dataset
    const current = this.counts.get(key) || { name, xp: Number(xp), count: 0 }
    this.counts.set(key, { ...current, count: current.count + 1 })
    this.render()
  }

  addAgain(event) {
    this.change(event, 1)
  }

  remove(event) {
    this.change(event, -1)
  }

  change(event, step) {
    const key = event.currentTarget.closest("li").dataset.key
    const current = this.counts.get(key)
    if (current.count + step <= 0) this.counts.delete(key)
    else this.counts.set(key, { ...current, count: current.count + step })
    this.render()
  }

  render() {
    const boardLines = [...this.boardCounts].map(([key, creature]) => this.lineFor(key, creature, { onBoard: true }))
    const handLines = [...this.counts].map(([key, creature]) => this.lineFor(key, creature, { onBoard: false }))
    this.chosenTarget.replaceChildren(...boardLines, ...handLines)
    const creatures = [...this.boardCounts.values(), ...this.counts.values()]
    const total = creatures.reduce((sum, creature) => sum + creature.xp * creature.count, 0)
    this.emptyTarget.hidden = creatures.length > 0
    this.summaryTarget.hidden = creatures.length === 0
    this.totalTarget.textContent = `${this.format.format(total)} XP`
    this.verdictTarget.textContent = this.verdict(total)
  }

  lineFor(key, creature, { onBoard }) {
    const line = this.lineTarget.content.firstElementChild.cloneNode(true)
    line.dataset.key = key
    line.querySelector("[data-encounter-line=name]").textContent = creature.name
    line.querySelector("[data-encounter-line=count]").textContent = creature.count
    line.querySelector("[data-encounter-line=xp]").textContent = `${this.format.format(creature.xp * creature.count)} XP`
    const source = line.querySelector("[data-encounter-line=source]")
    source.hidden = !onBoard
    source.textContent = onBoard ? this.onBoardValue : ""
    const remove = line.querySelector("[data-encounter-line=remove]")
    const add = line.querySelector("[data-encounter-line=add]")
    remove.setAttribute("aria-label", `− ${creature.name}`)
    add.setAttribute("aria-label", `+ ${creature.name}`)
    remove.classList.toggle("invisible", onBoard)
    add.classList.toggle("invisible", onBoard)
    remove.disabled = onBoard
    add.disabled = onBoard
    return line
  }

  // The first difficulty whose budget the total stays within, or beyond the last one
  verdict(total) {
    const reached = this.difficultiesValue.find((difficulty) => total <= difficulty.budget)
    return reached ? `${this.difficultyValue} ${reached.label}` : this.aboveValue
  }
}
