import rss from "@astrojs/rss";
import { getCollection } from "astro:content";
import type { APIContext } from "astro";

/** Deterministic fallback used when a page carries no frontmatter date. */
const FALLBACK_DATE = new Date("2026-01-01T00:00:00Z");

/**
 * Returns a publication date for a docs entry: its frontmatter
 * `pubDate` or `date` when present, otherwise the fixed fallback date
 * so feed output stays reproducible across builds.
 */
function entryDate(data: Record<string, unknown>): Date {
  const raw = data.pubDate ?? data.date ?? data.lastUpdated;
  if (raw instanceof Date) return raw;
  if (typeof raw === "string" || typeof raw === "number") {
    const parsed = new Date(raw);
    if (!Number.isNaN(parsed.getTime())) return parsed;
  }
  return FALLBACK_DATE;
}

/** RSS feed of every documentation and guide page under `/rss.xml`. */
export async function GET(context: APIContext) {
  const docs = await getCollection("docs");

  return rss({
    title: "VaelShell Documentation",
    description: "C/TypeScript-flavored shell and scripting language built in Blood.",
    site: context.site ?? "https://vaelshell.vaelworks.dev",
    items: docs
      .map((entry) => ({
        title: entry.data.title,
        description: entry.data.description ?? "",
        link: entry.id && entry.id !== "index" ? `/${entry.id}/` : "/",
        pubDate: entryDate(entry.data as Record<string, unknown>),
      }))
      .sort((a, b) => b.pubDate.getTime() - a.pubDate.getTime()),
  });
}
