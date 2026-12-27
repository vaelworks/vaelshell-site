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

// https://astro.build/config
export default defineConfig({
  site: "https://vaelshell.vaelworks.dev",
  integrations: [
    starlight({
      title: "VaelShell",
      description: "C/TypeScript-flavored shell and scripting language built in Blood.",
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
      ],
      customCss: ["./src/styles/custom.css"],
      expressiveCode: {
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
