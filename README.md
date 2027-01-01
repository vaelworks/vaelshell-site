# vaelshell-site

Documentation site for VaelShell (`vsh`), built with Astro and Starlight.
Published at <https://vaelshell.com> (and <https://www.vaelshell.com>).

## Develop

```sh
pnpm install
pnpm dev
```

## Build & Verify

```sh
pnpm exec astro sync
pnpm build
pnpm test
pnpm preview
```

Output is written to `dist/`, including the RSS feed at `/rss.xml`, sitemap at
`/sitemap-index.xml`, `robots.txt`, hosted installer scripts, and the Pagefind
search index under `dist/pagefind/`. `pnpm test` runs `eng/verify.ts` to verify
theme rules (no blur, cyan, hover lift), required built artifacts, canonical
`https://vaelshell.com` URLs, self-hosted fonts, and internal links/anchors.

## Deploy

The site deploys as a static-assets Cloudflare Worker configured in
`wrangler.jsonc` (`vaelshell-site`, custom domains `vaelshell.com` and
`www.vaelshell.com`). Pushes to `main` deploy automatically via
`.github/workflows/deploy.yml` (requiring `CLOUDFLARE_API_TOKEN` and
`CLOUDFLARE_ACCOUNT_ID` repository secrets). Pull requests to `main` run
`.github/workflows/ci.yml`.

Documentation pages live in `src/content/docs/`; the sidebar is configured
in `astro.config.mjs`. The VaelShell TextMate grammar in
`src/assets/vaelshell.tmLanguage.json` provides syntax highlighting for
`vsh`, `vaelshell`, and `vshm` code blocks.
