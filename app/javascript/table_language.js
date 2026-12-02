// A table plays in the language of its template (decision of 2 December). The pages that play in it (the game room,
// the creation of a character: <body data-table-language>) say so to the server with each of their requests, so that
// the controllers they share with « Préparer ma campagne » (NPCs, catalogs, maps), which plays in the language of the
// app, answer in the language of the table (Locale concern). The server ignores the header on a visit of a whole page:
// a link out of the room opens its page in the language of the app
//
// The mark is read on <body>, never on <html>: a visit by Turbo replaces the <body>, but copies on <html> only its lang
// and dir. On <html>, a room entered from « Mes tables » missed the mark, and a page left from the room kept it
const TABLE_LANGUAGE_HEADER = "X-Table-Language"

const playsInTableLanguage = () => document.body.hasAttribute("data-table-language")

// For the requests a controller sends itself with fetch
export const tableLanguageHeaders = () => (playsInTableLanguage() ? { [TABLE_LANGUAGE_HEADER]: "1" } : {})

// For the requests of Turbo: links and forms in a frame, Turbo Streams
document.addEventListener("turbo:before-fetch-request", ({ detail: { fetchOptions } }) => {
  Object.assign(fetchOptions.headers, tableLanguageHeaders())
})
