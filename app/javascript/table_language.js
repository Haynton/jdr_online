// A table plays in the language of its template (decision of 2 December). The pages that play in it (the game room,
// the creation of a character: <html data-table-language>) say so to the server with each of their requests, so that
// the controllers they share with « Préparer ma campagne » (NPCs, catalogs, maps), which plays in the language of the
// app, answer in the language of the table (Locale concern). The server ignores the header on a visit of a whole page:
// a link out of the room opens its page in the language of the app
const TABLE_LANGUAGE_HEADER = "X-Table-Language"

const playsInTableLanguage = () => document.documentElement.hasAttribute("data-table-language")

// For the requests a controller sends itself with fetch
export const tableLanguageHeaders = () => (playsInTableLanguage() ? { [TABLE_LANGUAGE_HEADER]: "1" } : {})

// For the requests of Turbo: links and forms in a frame, Turbo Streams
document.addEventListener("turbo:before-fetch-request", ({ detail: { fetchOptions } }) => {
  Object.assign(fetchOptions.headers, tableLanguageHeaders())
})
