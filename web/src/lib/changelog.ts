// Every release's changelog, baked in at build time. The release workflow
// regenerates src/changelog.json from changelog/ (.github/scripts/changelog.py)
// each time it publishes a version, in the release's pull request, and Railway
// redeploys the site when that merges.
import data from "@/changelog.json"

export type Kind = "new" | "improved" | "fixed"

export type Entry = {
  slug: string
  title: string
  kind: Kind
  summary: string
  body: string
  layoutComparison?: { before: string; after: string; caption: string } | null
  screenshots: { url: string; caption: string }[]
  videos?: { url: string; poster: string; caption: string }[]
  /** The same view before and after the change, to drag a divider across. */
  comparisons?: { before: string; after: string; caption: string }[]
}

/** One thing to look at in a change: a clip, a before and after pair, or a picture. `url` names it. */
export type Media =
  | { kind: "video"; url: string; poster: string; caption: string }
  | { kind: "compare"; url: string; before: string; caption: string }
  | { kind: "image"; url: string; caption: string }

/** A change's footage and pictures in the order they're browsed: clips, then comparisons, then screenshots. */
export function mediaOf(e: Entry): Media[] {
  return [
    ...(e.videos ?? []).map((v) => ({ kind: "video" as const, ...v })),
    ...(e.comparisons ?? []).map((c) => ({
      kind: "compare" as const,
      url: c.after,
      before: c.before,
      caption: c.caption,
    })),
    ...e.screenshots.map((s) => ({ kind: "image" as const, ...s })),
  ]
}

/** The still that stands for it: a clip's poster, a comparison's "after", or the picture. */
export const stillOf = (m: Media) => (m.kind === "video" ? m.poster : m.url)

/**
 * What a changelog link points at: a release (`#v2.1.0`), one of its changes (`#v2.1.0-fire-and-smoke`), or one
 * clip or picture of a change, counted from 1 (`#v2.1.0-fire-and-smoke/3`). `item` counts from 0.
 */
export function parseHash(hash: string): { id: string; item: number } {
  let id: string
  try {
    id = decodeURIComponent(hash.replace(/^#/, ""))
  } catch {
    return { id: "", item: 0 }
  }
  const m = id.match(/^(.*)\/(\d+)$/)
  return m ? { id: m[1], item: Math.max(0, Number(m[2]) - 1) } : { id, item: 0 }
}

/** The link to a change's clip or picture; its first is the change's own link. */
export function itemHash(tag: string, slug: string, item: number) {
  return `#${tag}-${slug}${item > 0 ? `/${item + 1}` : ""}`
}

export type Release = {
  version: string
  tag: string
  name: string
  date: string
  summary: string
  url: string
  pull_requests: number[]
  entries: Entry[]
}

export const releases = data.releases as Release[]

export const KIND_LABELS: Record<Kind, string> = { new: "New", improved: "Improved", fixed: "Fixed" }
export const KINDS: Kind[] = ["new", "improved", "fixed"]

/** Release and entry links also arrive from older game versions. Invalid hashes open the latest. */
export function releaseForHash(hash: string): Release | undefined {
  const { id } = parseHash(hash)
  return releases.find((r) => id === r.tag || r.entries.some((e) => id === `${r.tag}-${e.slug}`)) ?? releases[0]
}

export function formatDate(iso: string) {
  const d = new Date(`${iso}T12:00:00Z`)
  return Number.isNaN(d.getTime())
    ? iso
    : d.toLocaleDateString(undefined, { day: "numeric", month: "long", year: "numeric" })
}

// A released change's picture, as the release links it (on GitHub, from the
// changelog/ folder), and the small copy of it the site's build makes for the
// Updates page's lists (.github/scripts/changelog_thumbs.py).
const PICTURE =
  /^https:\/\/raw\.githubusercontent\.com\/[^/]+\/[^/]+\/[^/]+\/changelog\/(v[^/]+\/[^/]+\/[^/]+\.(?:jpe?g|png|webp))$/i

/** The small copy of a changelog picture for a list or a strip, or the picture itself if it isn't one of the release's. */
export function thumbnail(url: string) {
  const path = url.match(PICTURE)?.[1]
  return path ? `/changelog-thumbs/${path}.jpg` : url
}

/** A release's screenshots, in entry order. */
export function screenshotsOf(r: Release) {
  return r.entries.flatMap((e) => e.screenshots.map((s) => ({ ...s, entry: e.title })))
}
