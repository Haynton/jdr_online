import "@hotwired/turbo-rails"

const TurboCableStreamSource = customElements.get("turbo-cable-stream-source")

// A live stream of a game table whose messages are numbered (LiveStreamJournal): each one is shown in order, and one
// missed (the connection down, a message lost on the way, sent while the page was drawn) is asked again before the
// next one. When they are no longer kept, the page is told to draw the room again (table-stream:expired)
class TableStreamSource extends TurboCableStreamSource {
  connectedCallback() {
    this.lastPosition ??= Number(this.getAttribute("position"))
    this.steps ??= Promise.resolve()
    return super.connectedCallback()
  }

  dispatchMessageEvent({ position, content }) {
    this.inTurn(() => this.receive(position, content))
  }

  subscriptionConnected() {
    super.subscriptionConnected()
    this.inTurn(() => this.catchUp())
  }

  // One step at a time: a message that arrives while the missed ones are asked for waits for them
  inTurn(step) {
    this.steps = this.steps.then(step).catch(() => {})
  }

  async receive(position, content) {
    if (position > this.lastPosition + 1) await this.catchUp()
    if (position === this.lastPosition + 1) this.show(position, content)
  }

  show(position, content) {
    if (position <= this.lastPosition) return

    this.lastPosition = position
    super.dispatchMessageEvent(content)
  }

  async catchUp() {
    const url = new URL(this.getAttribute("catch-up-url"), window.location.href)
    url.searchParams.set("signed_stream_name", this.getAttribute("signed-stream-name"))
    url.searchParams.set("after", this.lastPosition)
    const response = await fetch(url, { headers: { Accept: "application/json" } })
    if (!response.ok) return

    const { messages, last_position: lastPosition, expired } = await response.json()
    if (expired) return this.startOver(lastPosition)

    messages.forEach(({ position, content }) => this.show(position, content))
  }

  startOver(lastPosition) {
    this.lastPosition = lastPosition
    this.dispatchEvent(new CustomEvent("table-stream:expired", { bubbles: true }))
  }
}

if (customElements.get("table-stream-source") === undefined) {
  customElements.define("table-stream-source", TableStreamSource)
}
