import { defineConfig } from "astro/config";
import starlight from "@astrojs/starlight";
import { readFileSync } from "node:fs";

/** VaelShell TextMate grammar, loaded so ```vsh / ```vaelshell blocks highlight correctly. */
const vaelshellGrammar = {
  ...JSON.parse(
    readFileSync(new URL("./src/assets/vaelshell.tmLanguage.json", import.meta.url), "utf-8"),
  ),
  name: "vsh",
  aliases: ["vaelshell", "vshm"],
};

function hslToHex(hue, sat, light, alpha) {
  const c = (1 - Math.abs(2 * light - 1)) * sat;
  const x = c * (1 - Math.abs(((hue / 60) % 2) - 1));
  const m = light - c / 2;
  let r1 = 0;
  let g1 = 0;
  let b1 = 0;
  if (hue < 60) [r1, g1, b1] = [c, x, 0];
  else if (hue < 120) [r1, g1, b1] = [x, c, 0];
  else if (hue < 180) [r1, g1, b1] = [0, c, x];
  else if (hue < 240) [r1, g1, b1] = [0, x, c];
  else if (hue < 300) [r1, g1, b1] = [x, 0, c];
  else [r1, g1, b1] = [c, 0, x];
  const toHex = (n) =>
    Math.round((n + m) * 255)
      .toString(16)
      .padStart(2, "0");
  return `#${toHex(r1)}${toHex(g1)}${toHex(b1)}${alpha}`;
}

/** Shifts any cyan-hue hex (165°-205°, S >= 0.15) to emerald (145°) or cobalt (218°). */
function remapCyanHex(value) {
  if (typeof value !== "string" || !/^#[a-f\d]{6}(?:[a-f\d]{2})?$/i.test(value)) {
    return value;
  }
  const r = parseInt(value.slice(1, 3), 16) / 255;
  const g = parseInt(value.slice(3, 5), 16) / 255;
  const b = parseInt(value.slice(5, 7), 16) / 255;
  const alpha = value.slice(7);
  const high = Math.max(r, g, b);
  const low = Math.min(r, g, b);
  const delta = high - low;
  if (delta === 0) return value;
  const light = (high + low) / 2;
  const sat = delta / (1 - Math.abs(2 * light - 1));
  if (sat < 0.15) return value;
  const hue =
    (360 +
      60 *
        (high === r
          ? (g - b) / delta
          : high === g
            ? 2 + (b - r) / delta
            : 4 + (r - g) / delta)) %
    360;
  if (hue < 165 || hue > 205) return value;
  const targetHue = hue < 180 ? 145 : 218;
  return hslToHex(targetHue, sat, light, alpha);
}

/** Removes cyan hues from Expressive Code / Shiki theme tokens and UI colors. */
function stripCyanFromTheme(theme) {
  if (theme.fg) theme.fg = remapCyanHex(theme.fg);
  if (theme.bg) theme.bg = remapCyanHex(theme.bg);
  if (theme.colors) {
    for (const key of Object.keys(theme.colors)) {
      theme.colors[key] = remapCyanHex(theme.colors[key]);
    }
  }
  if (Array.isArray(theme.settings)) {
    for (const entry of theme.settings) {
      if (entry.settings?.foreground) {
        entry.settings.foreground = remapCyanHex(entry.settings.foreground);
      }
      if (entry.settings?.background) {
        entry.settings.background = remapCyanHex(entry.settings.background);
      }
    }
  }
  return theme;
}

// Runs before paint. The theme id lives in `<html data-vaelshell-theme>`, and
// Starlight's own `data-theme` and `colorScheme` stay synchronized so light and
// dark styles apply without flash.
const themeInitScript = `(() => {
  try {
    var themes = {
      'ember-charcoal': 'dark',
      'alabaster-amber': 'light',
      'obsidian-amethyst': 'dark',
      'midnight-cobalt': 'dark',
      'nordic-slate': 'light',
      'verdant-terminal': 'dark'
    };
    var saved = localStorage.getItem('vaelshell-theme-v1');
    var theme = saved && themes[saved] ? saved : 'ember-charcoal';
    var mode = themes[theme];
    var root = document.documentElement;
    root.dataset.vaelshellTheme = theme;
    root.dataset.theme = mode;
    root.style.colorScheme = mode;
    if (localStorage.getItem('starlight-theme') !== mode) {
      localStorage.setItem('starlight-theme', mode);
    }
  } catch (_) {}
})();`;

// https://astro.build/config
export default defineConfig({
  site: process.env.SITE_URL ?? "https://vaelshell.com",
  integrations: [
    starlight({
      title: "VaelShell",
      description: "C/TypeScript-flavored shell and scripting language built in Blood.",
      favicon: "/favicon.svg",
      social: [
        {
          icon: "github",
          label: "VaelShell on GitHub",
          href: "https://github.com/vaelworks/vaelshell",
        },
        {
          icon: "rss",
          label: "RSS feed",
          href: "/rss.xml",
        },
      ],
      head: [
        {
          tag: "link",
          attrs: {
            rel: "alternate",
            type: "application/rss+xml",
            title: "VaelShell Documentation",
            href: "/rss.xml",
          },
        },
        {
          tag: "script",
          content: themeInitScript,
        },
      ],
      components: {
        ThemeSelect: "./src/components/ThemeSelect.astro",
      },
      customCss: [
        "@fontsource/ibm-plex-sans/400.css",
        "@fontsource/ibm-plex-sans/500.css",
        "@fontsource/ibm-plex-sans/600.css",
        "@fontsource/ibm-plex-sans/700.css",
        "@fontsource/jetbrains-mono/400.css",
        "@fontsource/jetbrains-mono/500.css",
        "@fontsource/jetbrains-mono/600.css",
        "./src/styles/custom.css",
      ],
      expressiveCode: {
        customizeTheme: stripCyanFromTheme,
        shiki: {
          langs: [vaelshellGrammar],
        },
      },
      pagefind: true,
      sidebar: [
        {
          label: "Getting Started",
          items: [
            { slug: "getting-started/overview", label: "Overview" },
            { slug: "getting-started/installation", label: "Installation" },
            { slug: "getting-started/quick-start", label: "Quick Start" },
            { slug: "getting-started/cli-options", label: "CLI Options" },
            { slug: "getting-started/release-targets-and-alpine", label: "Release Targets and Alpine Docker" },
          ],
        },
        {
          label: "Language Reference",
          items: [
            { slug: "reference/data-types", label: "Data Types" },
            { slug: "reference/variables-and-env", label: "Variables and Environment" },
            { slug: "reference/strings-and-interpolation", label: "Strings and Interpolation" },
            { slug: "reference/control-flow", label: "Control Flow" },
            { slug: "reference/functions-and-attributes", label: "Functions and Attributes" },
          ],
        },
        {
          label: "Shell & Interactive",
          items: [
            { slug: "shell/builtins-and-host", label: "Builtins and Host" },
            { slug: "shell/profiles-and-vshrc", label: "Profiles and .vshrc" },
            { slug: "shell/history-and-prompts", label: "History and Prompts" },
            { slug: "shell/tab-completion", label: "Tab Completion" },
            { slug: "shell/posix-fallbacks", label: "POSIX Fallbacks" },
          ],
        },
        {
          label: "Standard Library & Tooling",
          items: [
            { slug: "stdlib/data-formats", label: "Data Formats" },
            { slug: "stdlib/ansi-log-progress", label: "ANSI, Log, and Progress" },
            { slug: "stdlib/system-paths-workers", label: "System, Paths, and Workers" },
            { slug: "stdlib/testing-and-assert", label: "Testing and Assert" },
            { slug: "stdlib/secrets-protect-and-binary", label: "Secrets, protect/unprotect, and Binary" },
            { slug: "stdlib/os-modules", label: "OS Modules (win/, linux/, darwin/)" },
            { slug: "stdlib/filesystem-regex-and-http", label: "Filesystem, Regex, and HTTP" },
            { slug: "stdlib/modules-and-pkg", label: "Modules and pkg" },
            { slug: "stdlib/lsp-and-editors", label: "LSP and Editors" },
          ],
        },
        {
          label: "How-To Guides",
          items: [
            { slug: "guides/cli-script-with-help-and-tab", label: "CLI Script with Help and Tab Completion" },
            { slug: "guides/project-vshrc-environments", label: "Project .vshrc Environments" },
            { slug: "guides/parallel-workers-and-progress", label: "Parallel Workers and Progress" },
            { slug: "guides/cross-platform-scripts", label: "Cross-Platform Scripts" },
            { slug: "guides/testing-scripts-and-modules", label: "Testing Scripts and Modules" },
            { slug: "guides/editor-setup-and-lsp", label: "Editor Setup and LSP" },
            { slug: "guides/authoring-git-module", label: "Authoring a Git Module" },
          ],
        },
      ],
    }),
  ],
});
