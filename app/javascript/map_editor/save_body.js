// keepalive lets a save finish when the page is left right after a stroke, but the browser refuses a keepalive body
// over 64 KB: a large drawn map (60 × 60 cells) never saved. Kept only under that size, with room for the form
const KEEPALIVE_LIMIT = 60_000

export const fitsKeepalive = (...texts) => new Blob(texts).size < KEEPALIVE_LIMIT
