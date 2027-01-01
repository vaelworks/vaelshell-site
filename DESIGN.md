# VaelShell site design system

This document records the typography, themes, contrast ratios, and visual constraints for `vaelshell-site` (`https://vaelshell.com`).

## Typography

- **UI and prose font:** `IBM Plex Sans` (weights `400`, `500`, `600`, `700`), self-hosted via `@fontsource/ibm-plex-sans`.
- **Code and terminal font:** `JetBrains Mono` (weights `400`, `500`, `600`), self-hosted via `@fontsource/jetbrains-mono`.
- **Numeric alignment:** `font-variant-numeric: tabular-nums` is enabled on markdown tables, inline code, Expressive Code blocks, and line gutters.

## Color themes

The site supports 6 themes stored in `localStorage` under `vaelshell-theme-v1`, defaulting to `ember-charcoal`. The most recent dark selection is stored under `vaelshell-last-dark-v1`, and Starlight's `starlight-theme` key stays synchronized for Expressive Code light/dark palettes.

Every theme sets explicit `color-scheme`, stepped opaque canvas and surface tokens, `1px` hairline borders, high-contrast prose accents, and primary buttons meeting WCAG 2.1 AA+ (`>= 4.5:1`; minimum `5.70:1` across all themes). Cyan hues (165°-205° with saturation >= 0.15) are excluded across all palettes.

| Theme ID | Display name | Mode | Canvas | Surface 1 | Surface 2 | Hairline | Ink / Muted | Accent high | Button (`bg` / `fg`) | Button contrast |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `ember-charcoal` | Ember Charcoal (Dark) | Dark (Default) | `#0C0B0A` | `#141210` | `#1E1B18` | `#302B27` | `#F4F0EA` / `#B5AEA4` | `#FBBF24` | `#F59E0B` / `#0C0B0A` | 9.16:1 |
| `alabaster-amber` | Alabaster Amber (Light) | Light | `#FAF8F5` | `#FFFFFF` | `#EFECE6` | `#D6D1C7` | `#181614` / `#57524B` | `#9A3412` | `#9A3412` / `#FFFFFF` | 7.31:1 |
| `obsidian-amethyst` | Obsidian Amethyst (Dark) | Dark | `#0B0912` | `#141020` | `#1E1830` | `#33294D` | `#F2EFF9` / `#ACA3C4` | `#C4B5FD` | `#7C3AED` / `#FFFFFF` | 5.70:1 |
| `midnight-cobalt` | Midnight Cobalt (Dark) | Dark | `#0A0E17` | `#111726` | `#1A2338` | `#2C3957` | `#ECF1FA` / `#9CA9C4` | `#7DB4FF` | `#60A5FA` / `#0A0E17` | 7.59:1 |
| `nordic-slate` | Nordic Slate (Light) | Light | `#F5F7FA` | `#FFFFFF` | `#E9EEF5` | `#CDD7E6` | `#111827` / `#4A5568` | `#1E40AF` | `#1D4ED8` / `#FFFFFF` | 6.70:1 |
| `verdant-terminal` | Verdant Terminal (Dark) | Dark | `#080D0B` | `#101915` | `#182620` | `#284035` | `#EDF5F0` / `#9AB2A6` | `#6EE7A0` | `#4ADE80` / `#080D0B` | 11.23:1 |

## Light and dark pairing

Clicking the mode toggle button in `src/components/ThemeSelect.astro` switches paired themes:

- `ember-charcoal` pairs with `alabaster-amber`
- `midnight-cobalt` pairs with `nordic-slate`
- `obsidian-amethyst` and `verdant-terminal` toggle to `alabaster-amber` and restore the most recent dark theme when toggled back

## Visual constraints

- Solid, opaque surfaces separated by `1px` `--vs-border` hairlines with zero `blur`, `backdrop-filter`, or `drop-shadow` effects.
- Flat elevation with zero `translateY` hover lifts, zero `bg-clip-text` gradients, and zero `box-shadow` swatch rings.
- Specific CSS property transitions (`border-color`, `background-color`, `color`) only — zero `transition: all`.
- Pre-paint initialization in `astro.config.mjs` and `src/components/ThemeSelect.astro` synchronizes `<html data-vaelshell-theme>`, `data-theme`, `colorScheme`, `<select>` values, and swatch indicators before first paint.
- Enforced automatically by `pnpm test` (`eng/verify.ts`).
