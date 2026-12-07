import { Turbo } from "@hotwired/turbo-rails"

const TurboCableStreamSource = customElements.get("turbo-cable-stream-source")
// What plays when it comes in, and is shown at once when it comes from a catch-up (data-caught-up): the dice of a roll
// The number of a message, in a comment before its turbo streams (LiveStreamJournal.numbered)
const POSITION_COMMENT = /^<!-- live-stream-position: (\d+) -->/
const CATCH_UP_TIMEOUT = 10000
const PLAYED_ON_ARRIVAL = '[data-controller~="dice-roll-animation"]'

// The elements that play on arrival, marked in the turbo streams of a message and in the templates they hold
const markCaughtUp = (fragment) => {
  fragment.querySelectorAll(PLAYED_ON_ARRIVAL).forEach((element) => element.setAttribute("data-caught-up", ""))
  fragment.querySelectorAll("template").forEach((template) => markCaughtUp(template.content))
}

const caughtUpContent = (content) => {
  const holder = document.createElement("template")
  holder.innerHTML = content
  markCaughtUp(holder.content)
  return holder.innerHTML
}

// Messages shown in their order (LiveStreamJournal); one missed is asked again before the next one, and when the page
// is seen again (a phone put to sleep loses messages without a word)
class TableStreamSource extends TurboCableStreamSource {
  connectedCallback() {
    this.lastPosition ??= Number(this.getAttribute("position"))
    this.steps ??= Promise.resolve()
    this.catchUpWhenSeenAgain ??= () => {
      if (document.visibilityState === "visible" && this.hasAttribute("connected")) this.inTurn(() => this.catchUp())
    }
    document.addEventListener("visibilitychange", this.catchUpWhenSeenAgain)
    return super.connectedCallback()
  }

  disconnectedCallback() {
    document.removeEventListener("visibilitychange", this.catchUpWhenSeenAgain)
    return super.disconnectedCallback()
  }

  dispatchMessageEvent(message) {
    const position = message.match(POSITION_COMMENT)?.[1]
    if (position === undefined) return super.dispatchMessageEvent(message)

    this.inTurn(() => this.receive(Number(position), message))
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

  show(position, content, { caughtUp = false } = {}) {
    // Out of the page (moved by Turbo), nobody hears it: the catch-up of its next connection shows it
    if (position <= this.lastPosition || !this.isConnected) return

    this.lastPosition = position
    this.setAttribute("position", position) // a copy kept by Turbo for « Back » starts from there
    super.dispatchMessageEvent(caughtUp ? caughtUpContent(content) : content)
  }

  async catchUp() {
    const url = new URL(this.getAttribute("catch-up-url"), window.location.href)
    url.searchParams.set("signed_stream_name", this.getAttribute("signed-stream-name"))
    url.searchParams.set("after", this.lastPosition)
    // A request stuck on a bad network would hold every message that follows
    const signal = AbortSignal.timeout(CATCH_UP_TIMEOUT)
    const response = await fetch(url, { headers: { Accept: "application/json" }, signal })
    if (!response.ok) return

    const { messages, last_position: lastPosition, expired } = await response.json()
    if (expired) return this.startOver(lastPosition)

    messages.forEach(({ position, content }) => this.show(position, content, { caughtUp: true }))
  }

  // A page that draws itself again calls preventDefault (stream_resync_controller.js); any other one is visited again
  startOver(lastPosition) {
    this.lastPosition = lastPosition
    this.setAttribute("position", lastPosition)
    const expired = new CustomEvent("table-stream:expired", { bubbles: true, cancelable: true })
    if (this.dispatchEvent(expired)) Turbo.visit(window.location.href, { action: "replace" })
  }
}

if (customElements.get("table-stream-source") === undefined) {
  customElements.define("table-stream-source", TableStreamSource)
}
