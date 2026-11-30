import { Controller } from "@hotwired/stimulus"

// A table never shows a cover without a picture (decision of 30 November): a picture that cannot be shown gives its
// place to the default cover (url), never a « ? ».
// On an error of loading (error->cover-fallback#failed), a picture the server still knows is asked for once more, at
// a new address (retry=1, past what the browser kept): the cover of the chosen table of « Mes tables » could fail in
// Anthony's browser while its card showed it. If it fails again, or if the server does not know it (lost by the
// storage), the default cover takes its place. Nothing is done at the connection: a picture brought by Turbo looked
// broken there before it had started to load.
// The answer of the server is read without following a redirection (redirect: manual): in production it would lead to
// Cloudinary, another site whose answer the page cannot read; a redirection of the site means the picture is known.
// A picture of the page itself (data: or blob:, the one just framed) and the default cover are never replaced
export default class extends Controller {
  static values = { url: String }

  async failed() {
    const source = this.element.getAttribute("src")
    if (!this.isServedByTheSite(source)) return

    const known = !this.askedAgain && await this.isKnownByTheServer(source)
    if (this.element.getAttribute("src") !== source) return
    if (known) return this.askAgain(source)

    this.element.src = this.urlValue
  }

  async isKnownByTheServer(source) {
    const answer = await fetch(source, { method: "HEAD", redirect: "manual" }).catch(() => null)
    return Boolean(answer && (answer.ok || answer.type === "opaqueredirect"))
  }

  askAgain(source) {
    this.askedAgain = true
    const address = new URL(source, window.location.href)
    address.searchParams.set("retry", "1")
    this.element.src = `${address.pathname}${address.search}`
  }

  isServedByTheSite(source) {
    if (!source || source.startsWith("data:") || source.startsWith("blob:")) return false

    const address = new URL(source, window.location.href)
    const fallbackAddress = new URL(this.urlValue, window.location.href)
    return address.origin === window.location.origin && address.pathname !== fallbackAddress.pathname
  }
}
