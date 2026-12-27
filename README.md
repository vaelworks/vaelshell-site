# vaelshell-site

Documentation site for VaelShell (`vsh`), built with Astro and Starlight.
Published at <https://vaelshell.vaelworks.dev>.

## Develop

```sh
pnpm install
pnpm dev
```

## Build

```sh
pnpm build
pnpm preview
```

Output is written to `dist/`, including the RSS feed at `/rss.xml` and the
Pagefind search index under `dist/pagefind/`.

Documentation pages live in `src/content/docs/`; the sidebar is configured
in `astro.config.mjs`. The VaelShell TextMate grammar in
`src/assets/vaelshell.tmLanguage.json` provides syntax highlighting for
`vsh`, `vaelshell`, and `vshm` code blocks.
