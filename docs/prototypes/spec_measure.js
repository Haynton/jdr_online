// Measures every element tagged data-spec, in the mockup or in the application, so the two can be compared in numbers.
// Paste it in the browser console (or run it with the browser tool), then:
//   const mockup = specMeasure();            in the mockup
//   const app = specMeasure();               in the application, same width, same theme, same situation
//   specCompare(mockup, app);                lists every difference beyond half a pixel
// Colours are read as the site's named colours (« ink », « primary-soft », « ink/72 » for 72 % of ink): the light and the
// dark theme then give the same names, and a raw colour that is no named colour shows as it is.
// The mockup's stage is scaled to fit the window: sizes are read without that scale (offsetWidth, not the drawn box).

const MEASURED_STYLES = [
  "font-family", "font-size", "font-weight", "line-height", "letter-spacing", "text-transform", "color",
  "background-color", "border-top-width", "border-top-color", "border-radius", "box-shadow",
  "padding-top", "padding-right", "padding-bottom", "padding-left", "gap", "opacity",
];
const COLOR_STYLES = ["color", "background-color", "border-top-color"];

// The mockup's own variable names, said as the site's named colours (app/assets/tailwind/application.css)
const MOCKUP_COLOR_NAMES = {
  "--soft": "primary-soft", "--soft-ink": "primary-soft-ink", "--raised": "surface-raised", "--chosen": "chosen-line",
  ...Object.fromEntries([1, 2, 3, 4, 5, 6, 7, 8].map((tone) => [`--tone-${tone}`, `card-tone-${tone}`])),
};
const MOCKUP_ONLY_VARIABLES = ["--shadow", "--floor", "--grid", "--note"];

const channelsOf = (colour) => {
  const probe = document.createElement("canvas").getContext("2d");
  probe.fillStyle = "#000";
  probe.fillStyle = colour;
  const hex = probe.fillStyle;
  if (hex.startsWith("#")) return { red: parseInt(hex.slice(1, 3), 16), green: parseInt(hex.slice(3, 5), 16), blue: parseInt(hex.slice(5, 7), 16), alpha: 1 };
  const [red, green, blue, alpha = 1] = hex.match(/[\d.]+/g).map(Number);
  return { red, green, blue, alpha };
};

// Chrome writes a colour mixed with transparency as « color(srgb 0.15 0.13 0.10 / 0.72) »
const readColour = (value) => {
  const srgb = value.match(/color\(srgb ([\d.]+) ([\d.]+) ([\d.]+)(?: \/ ([\d.]+))?\)/);
  if (srgb) return { red: Math.round(srgb[1] * 255), green: Math.round(srgb[2] * 255), blue: Math.round(srgb[3] * 255), alpha: srgb[4] ? Number(srgb[4]) : 1 };
  const numbers = value.match(/[\d.]+/g);
  if (!numbers) return null;
  const [red, green, blue, alpha = 1] = numbers.map(Number);
  return { red, green, blue, alpha };
};

const namedColours = () => {
  const rootStyle = getComputedStyle(document.documentElement);
  const names = [];
  for (const property of rootStyle) {
    if (!property.startsWith("--") || MOCKUP_ONLY_VARIABLES.includes(property)) continue;
    const name = MOCKUP_COLOR_NAMES[property] || property.replace(/^--color-/, "").replace(/^--/, "");
    const value = rootStyle.getPropertyValue(property).trim();
    if (/^#|^rgb|^oklch|^color\(/.test(value)) names.push({ name, ...channelsOf(value) });
  }
  return names;
};

// Every named colour that matches, sorted: several names often share a value (brass, link and focus-ring)
const nameColour = (value, colours) => {
  const colour = readColour(value);
  if (!colour) return value;
  if (colour.alpha === 0) return "transparent";
  const matches = colours.filter((named) => ["red", "green", "blue"].every((channel) => Math.abs(named[channel] - colour[channel]) <= 1)).map((named) => named.name);
  if (!matches.length) return value;
  const strength = colour.alpha < 1 ? `/${Math.round(colour.alpha * 100)}` : "";
  return [...new Set(matches)].sort().map((name) => name + strength).join("|");
};

const firstFamily = (fontFamily) => fontFamily.split(",")[0].replaceAll('"', "").trim();

const describeElement = (element, rootBox, scale, colours) => {
  const box = element.getBoundingClientRect();
  const computed = getComputedStyle(element);
  const styles = Object.fromEntries(MEASURED_STYLES.map((property) => [property, computed.getPropertyValue(property)]));
  styles["font-family"] = firstFamily(styles["font-family"]);
  COLOR_STYLES.forEach((property) => { styles[property] = nameColour(styles[property], colours); });
  styles["box-shadow"] = styles["box-shadow"].replace(/rgba?\([^)]*\)|color\(srgb[^)]*\)/g, (colour) => nameColour(colour, colours));
  if (parseFloat(styles["border-top-width"]) === 0) delete styles["border-top-color"];
  return {
    width: element.offsetWidth ?? Math.round(box.width / scale),
    height: element.offsetHeight ?? Math.round(box.height / scale),
    left: Math.round((box.left - rootBox.left) / scale),
    top: Math.round((box.top - rootBox.top) / scale),
    text: element.textContent.trim().replace(/\s+/g, " ").slice(0, 40),
    ...styles,
  };
};

// One entry per name: the first element that carries it, positions read from the element named « root »
const specMeasure = ({ root = "turn-card" } = {}) => {
  const rootElement = document.querySelector(`[data-spec="${root}"]`);
  if (!rootElement) throw new Error(`Nothing tagged data-spec="${root}" on this page`);
  const rootBox = rootElement.getBoundingClientRect();
  const scale = rootBox.width / rootElement.offsetWidth || 1;
  const colours = namedColours();
  const measures = {};
  document.querySelectorAll("[data-spec]").forEach((element) => {
    const name = element.dataset.spec;
    if (!measures[name]) measures[name] = describeElement(element, rootBox, scale, colours);
  });
  return measures;
};

const sameColour = (expected, actual) => {
  const expectedNames = String(expected).split("|");
  return String(actual).split("|").some((name) => expectedNames.includes(name));
};

const sameValue = (property, expected, actual) => {
  if (COLOR_STYLES.includes(property)) return sameColour(expected, actual);
  const bothSizes = /^-?[\d.]+(px)?$/.test(String(expected)) && /^-?[\d.]+(px)?$/.test(String(actual));
  return bothSizes ? Math.abs(parseFloat(expected) - parseFloat(actual)) <= 0.5 : String(expected) === String(actual);
};

// Every name and property where the application differs from the mockup; « text » is shown, never compared
const specCompare = (mockup, application) => {
  const differences = [];
  Object.entries(mockup).forEach(([name, expected]) => {
    const actual = application[name];
    if (!actual) return differences.push({ name, property: "missing", expected: "present", actual: "absent" });
    Object.keys(expected).filter((property) => property !== "text").forEach((property) => {
      if (!sameValue(property, expected[property], actual[property])) differences.push({ name, property, expected: expected[property], actual: actual[property] });
    });
  });
  Object.keys(application).filter((name) => !mockup[name]).forEach((name) => differences.push({ name, property: "extra", expected: "absent", actual: "present" }));
  return differences;
};

window.specMeasure = specMeasure;
window.specCompare = specCompare;
