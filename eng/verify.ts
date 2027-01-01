import assert from "node:assert/strict";
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";

const CANONICAL_ORIGIN = "https://vaelshell.com";
const OLD_DOMAIN = "vaelshell.vaelworks.dev";

const read = (file: string): string => readFileSync(file, "utf8");

function listFiles(dir: string): string[] {
  if (!existsSync(dir)) return [];
  return readdirSync(dir).flatMap((name) => {
    const full = join(dir, name);
    return statSync(full).isDirectory() ? listFiles(full) : [full];
  });
}

function hexChannels(raw: string): [number, number, number] {
  const expanded = raw.length < 5 ? raw.replace(/./g, "$&$&") : raw;
  return [
    parseInt(expanded.slice(0, 2), 16) / 255,
    parseInt(expanded.slice(2, 4), 16) / 255,
    parseInt(expanded.slice(4, 6), 16) / 255,
  ];
}

function stripComments(source: string): string {
  return source
    .replace(/\/\*[\s\S]*?\*\//g, "")
    .replace(/<!--[\s\S]*?-->/g, "");
}

// 1. Authored CSS, Astro, and SVG checks: zero blur/backdrop-filter/drop-shadow/
// translateY/transition: all/bg-clip-text and zero cyan hues (165-205 deg, S >= 0.15).
const authoredFiles = [
  ...listFiles("src").filter((f) => /\.(css|astro)$/.test(f)),
  ...listFiles("public").filter((f) => /\.svg$/.test(f)),
];
assert(authoredFiles.length > 0, "Expected authored CSS, Astro, or SVG files");

const bannedPatterns: readonly [string, RegExp][] = [
  ["blur()", /\bblur\s*\(/i],
  ["backdrop-filter", /\bbackdrop-filter\s*:(?!\s*none\s*(?:;|$))/i],
  ["drop-shadow", /\bdrop-shadow\b/i],
  ["translateY", /\btranslateY\s*\(/i],
  ["transition: all", /\btransition\s*:\s*all\b/i],
  ["bg-clip-text", /\bbg-clip-text\b/i],
  ["background-clip: text", /\bbackground-clip\s*:\s*text\b/i],
  ["cyan keyword", /\b(?:aqua|cyan|teal|skyblue)\b/i],
];

for (const file of authoredFiles) {
  const source = read(file);
  const codeOnly = stripComments(source);
  for (const [label, pattern] of bannedPatterns) {
    assert(!pattern.test(codeOnly), `${file}: forbidden pattern ${label}`);
  }
  for (const match of source.matchAll(/#([a-f\d]{8}|[a-f\d]{6}|[a-f\d]{3,4})\b/gi)) {
    const hex = match[1];
    const [r, g, b] = hexChannels(hex);
    const high = Math.max(r, g, b);
    const low = Math.min(r, g, b);
    const delta = high - low;
    if (delta === 0) continue;
    const sat = delta / (1 - Math.abs(high + low - 1));
    if (sat < 0.15) continue;
    const hue =
      (360 +
        60 *
          (high === r
            ? (g - b) / delta
            : high === g
              ? 2 + (b - r) / delta
              : 4 + (r - g) / delta)) %
      360;
    assert(
      hue < 165 || hue > 205,
      `${file}: forbidden cyan hex #${hex} (hue ${hue.toFixed(1)}°, sat ${sat.toFixed(2)})`,
    );
  }
}

// 2. Required built artifacts and self-hosted fonts.
const requiredFiles = [
  "dist/index.html",
  "dist/404.html",
  "dist/sitemap-index.xml",
  "dist/robots.txt",
  "dist/_headers",
  "dist/rss.xml",
  "dist/favicon.svg",
  "dist/latest.txt",
  "dist/install.sh",
  "dist/install.ps1",
  "dist/install.vjs",
  "dist/install.vsh",
  "dist/editors/install.sh",
  "dist/editors/install.ps1",
  "dist/editors/install.vjs",
  "dist/editors/install.vsh",
];
for (const file of requiredFiles) {
  assert(existsSync(file) && statSync(file).isFile(), `Missing built artifact: ${file}`);
}

const astroAssets = listFiles("dist/_astro");
const woff2Files = astroAssets.filter((f) => f.endsWith(".woff2"));
assert(woff2Files.length > 0, "Expected self-hosted .woff2 files under dist/_astro/");
assert(
  woff2Files.some((f) => /ibm-plex-sans/i.test(f)),
  "Expected self-hosted IBM Plex Sans .woff2 under dist/_astro/",
);
assert(
  woff2Files.some((f) => /jetbrains-mono/i.test(f)),
  "Expected self-hosted JetBrains Mono .woff2 under dist/_astro/",
);

// Preserve public/_headers rules verbatim in dist/_headers.
const sourceHeaders = read("public/_headers");
const builtHeaders = read("dist/_headers");
assert.equal(builtHeaders, sourceHeaders, "dist/_headers must match public/_headers verbatim");

// 3. Canonical domain checks.
const robots = read("dist/robots.txt");
assert(
  robots.includes(`Sitemap: ${CANONICAL_ORIGIN}/sitemap-index.xml`),
  "dist/robots.txt must reference https://vaelshell.com/sitemap-index.xml",
);

const sitemapIndex = read("dist/sitemap-index.xml");
assert(
  sitemapIndex.includes(`${CANONICAL_ORIGIN}/sitemap-0.xml`),
  "dist/sitemap-index.xml must reference https://vaelshell.com/sitemap-0.xml",
);

const rssXml = read("dist/rss.xml");
assert(
  rssXml.includes(`<link>${CANONICAL_ORIGIN}/</link>`),
  "dist/rss.xml must reference https://vaelshell.com/",
);

const distTextFiles = listFiles("dist").filter((f) =>
  /\.(html|xml|txt|css|js|mjs|svg|json|sh|ps1|vjs|vsh)$/i.test(f),
);
for (const file of distTextFiles) {
  const content = read(file);
  assert(!content.includes(OLD_DOMAIN), `${file}: still references ${OLD_DOMAIN}`);
}

// 4. Zero noindex and zero external Google Fonts URLs in HTML; check all 6 themes exist.
const htmlFiles = listFiles("dist").filter((f) => f.endsWith(".html"));
assert(htmlFiles.length >= 33, `Expected at least 33 HTML pages, found ${htmlFiles.length}`);

const expectedThemes = [
  "ember-charcoal",
  "alabaster-amber",
  "obsidian-amethyst",
  "midnight-cobalt",
  "nordic-slate",
  "verdant-terminal",
];

const homeHtml = read("dist/index.html");
for (const themeId of expectedThemes) {
  assert(homeHtml.includes(`value="${themeId}"`), `dist/index.html missing theme option ${themeId}`);
}

const fileCache = new Map<string, string>();
function readCached(file: string): string {
  let content = fileCache.get(file);
  if (content === undefined) {
    content = read(file);
    fileCache.set(file, content);
  }
  return content;
}

let checkedLinks = 0;
let checkedAnchors = 0;

for (const file of htmlFiles) {
  const html = readCached(file);
  assert(!/noindex/i.test(html), `${file}: contains noindex`);
  assert(!/fonts\.googleapis\.com/i.test(html), `${file}: references fonts.googleapis.com`);
  assert(!/fonts\.gstatic\.com/i.test(html), `${file}: references fonts.gstatic.com`);
  assert(
    !/<svg[^>]*class="icon\b[^"]*"[^>]*>\s*<\/svg>/i.test(html),
    `${file}: contains empty Starlight icon SVG`,
  );
  for (const styleMatch of html.matchAll(/\sstyle="([^"]+)"/g)) {
    for (const hexMatch of styleMatch[1].matchAll(/#([a-f\d]{6})(?:[a-f\d]{2})?\b/gi)) {
      const hex = hexMatch[1];
      const [r, g, b] = hexChannels(hex);
      const high = Math.max(r, g, b);
      const low = Math.min(r, g, b);
      const delta = high - low;
      if (delta === 0) continue;
      const sat = delta / (1 - Math.abs(high + low - 1));
      if (sat < 0.15) continue;
      const hue =
        (360 +
          60 *
            (high === r
              ? (g - b) / delta
              : high === g
                ? 2 + (b - r) / delta
                : 4 + (r - g) / delta)) %
        360;
      assert(
        hue < 165 || hue > 205,
        `${file}: forbidden cyan inline style hex #${hex} (hue ${hue.toFixed(1)}°, sat ${sat.toFixed(2)})`,
      );
    }
  }

  // 5. Internal href="/...", src="/...", and #anchor resolution.
  for (const match of html.matchAll(/\b(?:href|src)="([^"]+)"/g)) {
    const rawUrl = match[1];
    if (rawUrl.startsWith("//")) continue;
    if (!rawUrl.startsWith("/") && !rawUrl.startsWith("#")) continue;
    if (rawUrl === "#") continue;

    const hashIndex = rawUrl.indexOf("#");
    const pathAndQuery = hashIndex >= 0 ? rawUrl.slice(0, hashIndex) : rawUrl;
    const rawAnchor = hashIndex >= 0 ? rawUrl.slice(hashIndex + 1) : "";
    const queryIndex = pathAndQuery.indexOf("?");
    const rawPath = queryIndex >= 0 ? pathAndQuery.slice(0, queryIndex) : pathAndQuery;

    let dest: string;
    if (rawPath === "") {
      dest = file;
    } else {
      const decodedPath = decodeURIComponent(rawPath);
      const candidate = join("dist", decodedPath.slice(1));
      if (decodedPath.endsWith("/")) {
        dest = join(candidate, "index.html");
      } else if (existsSync(candidate) && statSync(candidate).isDirectory()) {
        dest = join(candidate, "index.html");
      } else {
        dest = candidate;
      }
      assert(existsSync(dest) && statSync(dest).isFile(), `${file}: broken link ${rawUrl} -> ${dest}`);
      checkedLinks += 1;
    }

    if (rawAnchor !== "") {
      const anchor = decodeURIComponent(rawAnchor);
      const targetHtml = readCached(dest);
      assert(
        targetHtml.includes(`id="${anchor}"`) || targetHtml.includes(`id='${anchor}'`),
        `${file}: broken anchor ${rawUrl} in ${dest}`,
      );
      checkedAnchors += 1;
    }
  }
}

console.log(
  `Verified ${authoredFiles.length} authored files, ${woff2Files.length} .woff2 fonts, ` +
    `${htmlFiles.length} HTML pages, ${checkedLinks} internal links, ${checkedAnchors} anchors.`,
);
