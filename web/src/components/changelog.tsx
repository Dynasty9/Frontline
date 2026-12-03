import {
  ArrowLeftIcon,
  ArrowRightIcon,
  ArrowSquareOutIcon,
  CaretDownIcon,
  FilmStripIcon,
  PauseIcon,
  PlayIcon,
  XIcon,
} from "@phosphor-icons/react"
import { marked } from "marked"
import { useCallback, useEffect, useMemo, useRef, useState } from "react"
import { SectionLabel } from "@/components/battles"
import { Badge } from "@/components/ui/badge"
import { Button, buttonVariants } from "@/components/ui/button"
import { Card, CardContent, CardHeader } from "@/components/ui/card"
import { Stage, Thumb } from "@/components/changelog-media"
import { Dialog, DialogClose, DialogContent, DialogDescription, DialogTitle } from "@/components/ui/dialog"
import {
  type Entry,
  formatDate,
  itemHash,
  type Media,
  mediaOf,
  parseHash,
  stillOf,
  type Kind,
  KIND_LABELS,
  KINDS,
  type Release,
  releases,
  screenshotsOf,
} from "@/lib/changelog"
import { cn } from "@/lib/utils"

const KIND_STYLE: Record<Kind, string> = {
  new: "border-good/40 text-good",
  improved: "border-primary/40 text-primary",
  fixed: "border-sky-300/40 text-sky-300",
}

export function KindBadge({ kind }: { kind: Kind }) {
  return (
    <Badge variant="outline" className={cn("tracking-wider uppercase", KIND_STYLE[kind])}>
      {KIND_LABELS[kind]}
    </Badge>
  )
}

/** An entry's details: short markdown written for players, from the repo itself. */
function Details({ body }: { body: string }) {
  const html = useMemo(() => marked.parse(body, { async: false }), [body])
  if (!body) return null
  return (
    <div className="md mt-3 text-sm leading-relaxed text-muted-foreground" dangerouslySetInnerHTML={{ __html: html }} />
  )
}

type Shot = { url: string; caption: string }

/** Screenshots in a grid; click one to see it full size. */
function Screens({ shots, large = false }: { shots: Shot[]; large?: boolean }) {
  const [open, setOpen] = useState<Shot | null>(null)
  if (shots.length === 0) return null
  return (
    <>
      <div
        className={cn("mt-4 grid gap-3", shots.length > 1 && "sm:grid-cols-2", large && shots.length === 1 && "mt-0")}
      >
        {shots.map((s) => (
          <figure key={s.url}>
            <button
              type="button"
              onClick={() => setOpen(s)}
              className="group block w-full overflow-hidden bg-background focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary"
              aria-label={`Enlarge: ${s.caption}`}
            >
              <img
                src={s.url}
                alt={s.caption}
                loading="lazy"
                className={cn("w-full object-contain", large ? "max-h-[460px]" : "aspect-video")}
              />
            </button>
            {s.caption && <figcaption className="mt-1.5 text-xs text-muted-foreground">{s.caption}</figcaption>}
          </figure>
        ))}
      </div>
      <Dialog open={!!open} onOpenChange={(o) => !o && setOpen(null)}>
        <DialogContent className="max-w-[min(96vw,1600px)] gap-2 p-2 sm:max-w-[min(96vw,1600px)]">
          <DialogTitle className="sr-only">{open?.caption || "Screenshot"}</DialogTitle>
          {open && <img src={open.url} alt={open.caption} className="max-h-[85vh] w-full object-contain" />}
          <DialogDescription className="px-1 pb-1 text-sm">{open?.caption}</DialogDescription>
        </DialogContent>
      </Dialog>
    </>
  )
}

/** One clip or picture of a release: which change it belongs to, and where it comes in the release and in its change. */
type Slide = Media & { entry: Entry; entryIndex: number; item: number; flat: number }

const KIND_OF: Record<Media["kind"], string> = { video: "Video", compare: "Before and after", image: "Image" }

/**
 * A change's footage and pictures, browsed like a reel. Only the selected item mounts a player; thumbnails never
 * download the other clips. Past its first or last, browsing carries on into the change beside it that has any.
 */
function EntryGallery({
  slides,
  start,
  count,
  item,
  browse,
  open,
}: {
  /** every clip and picture in the release, in order; this change's are `count` of them from `start` */
  slides: Slide[]
  start: number
  count: number
  item: number
  browse: (flat: number) => void
  open: (flat: number) => void
}) {
  const strip = useRef<HTMLDivElement>(null)
  const at = start + item
  const slide = slides[at]

  // keep the selected thumbnail in view, moving only the strip (never the page)
  useEffect(() => {
    const el = strip.current
    const thumb = el?.children[item]
    if (!el || !(thumb instanceof HTMLElement)) return
    el.scrollTo({ left: thumb.offsetLeft - (el.clientWidth - thumb.clientWidth) / 2 })
  }, [item])

  const onStep = useCallback((direction: -1 | 1) => browse(at + direction), [browse, at])
  if (!slide) return null
  return (
    <div aria-label="Change gallery" className="min-w-0">
      <Stage
        showing="inline"
        keys="page"
        item={slide}
        prev={slides[at - 1]}
        next={slides[at + 1]}
        prevLabel={item === 0 ? "Browse back to the previous change" : undefined}
        nextLabel={item === count - 1 ? "Browse on to the next change" : undefined}
        onStep={onStep}
        onOpen={() => open(at)}
      />
      {count > 1 && (
        <div className="mt-4">
          <p className="mb-2 flex justify-between gap-3 font-mono text-xs text-muted-foreground">
            <span aria-live="polite">
              {item + 1} / {count} · {KIND_OF[slide.kind]}
            </span>
            <span aria-hidden="true" className="pointer-coarse:hidden">
              ← → to browse
            </span>
            <span aria-hidden="true" className="hidden pointer-coarse:inline">
              Swipe to browse
            </span>
          </p>
          <div ref={strip} className="relative flex gap-2 overflow-x-auto pb-2" aria-label="Choose an image or video">
            {slides.slice(start, start + count).map((m, i) => (
              <button
                key={m.url}
                type="button"
                aria-label={`${KIND_OF[m.kind]} ${i + 1}: ${m.caption}`}
                aria-pressed={item === i}
                onClick={() => browse(start + i)}
                className="relative w-24 shrink-0 border-2 border-transparent p-0.5 opacity-60 hover:opacity-100 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary aria-pressed:border-primary aria-pressed:opacity-100"
              >
                <Thumb src={stillOf(m)} className="aspect-video w-full object-cover" />
                {/* drawn, not written: the button is already named for what it shows */}
                {m.kind !== "image" && (
                  <span
                    aria-hidden="true"
                    data-tag={m.kind === "video" ? "VIDEO" : "B / A"}
                    className="absolute right-1 bottom-1 bg-background/90 px-1 font-mono text-[10px] text-foreground before:content-[attr(data-tag)]"
                  />
                )}
              </button>
            ))}
          </div>
        </div>
      )}
    </div>
  )
}

/**
 * The full screen: one clip or picture at a time with the change it belongs to, browsed with the same arrows, keys
 * and swipes across the whole release. As the reel it plays the release's clips back to back, each once, naming
 * each change as it comes.
 */
function Theatre({
  tag,
  slides,
  index,
  reel,
  onIndex,
  onClose,
}: {
  tag: string
  slides: Slide[]
  index: number
  reel: boolean
  onIndex: (index: number) => void
  onClose: () => void
}) {
  const [paused, setPaused] = useState(false)
  const slide = slides[index]
  const last = index === slides.length - 1
  const onStep = useCallback(
    (direction: -1 | 1) => {
      setPaused(false)
      onIndex(index + direction)
    },
    [onIndex, index]
  )
  // the reel stops on its last clip rather than closing under the viewer
  const onEnded = useCallback(() => (last ? setPaused(true) : onIndex(index + 1)), [last, onIndex, index])
  if (!slide) return null
  const again = paused && last
  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent
        showCloseButton={false}
        className="top-0 left-0 flex h-svh w-screen max-w-none translate-x-0 translate-y-0 flex-col gap-0 bg-background p-0 ring-0 sm:max-w-none"
      >
        <div className="flex items-center gap-3 border-b px-4 py-3">
          <div className="min-w-0 flex-1">
            <p className="flex flex-wrap items-center gap-x-3 gap-y-1 font-mono text-xs text-muted-foreground">
              <span className="tracking-wider text-primary">
                {tag}
                {reel && " / Reel"}
              </span>
              <span aria-live="polite">
                {index + 1} / {slides.length}
              </span>
              <KindBadge kind={slide.entry.kind} />
            </p>
            <DialogTitle className="mt-1 truncate font-display text-lg leading-tight font-semibold sm:text-2xl">
              {slide.entry.title}
            </DialogTitle>
          </div>
          {reel && (
            <Button
              variant="outline"
              size="sm"
              onClick={() => {
                if (again) onIndex(0)
                setPaused(again ? false : !paused)
              }}
            >
              {paused ? <PlayIcon /> : <PauseIcon />}
              {again ? "Play again" : paused ? "Play" : "Pause"}
            </Button>
          )}
          <DialogClose asChild>
            <Button variant="ghost" size="icon-sm" aria-label="Close">
              <XIcon />
            </Button>
          </DialogClose>
        </div>
        {reel && (
          // how far through the release's clips
          <div className="h-0.5 bg-border" aria-hidden="true">
            <div
              className="h-full bg-primary transition-[width] motion-reduce:transition-none"
              style={{ width: `${((index + 1) / slides.length) * 100}%` }}
            />
          </div>
        )}
        <div className="flex min-h-0 flex-1 items-center px-2 sm:px-6">
          <Stage
            className="w-full"
            showing={reel ? "reel" : "theatre"}
            keys="dialog"
            item={slide}
            prev={slides[index - 1]}
            next={slides[index + 1]}
            onStep={onStep}
            onEnded={reel ? onEnded : undefined}
            paused={paused}
          />
        </div>
        <DialogDescription className="mx-auto min-h-12 w-full max-w-4xl px-4 pb-4 text-center text-sm">
          {slide.caption}
        </DialogDescription>
      </DialogContent>
    </Dialog>
  )
}

function EntryBlock({
  entry,
  releaseTag,
  index,
  total,
  move,
  item,
  ...gallery
}: {
  entry: Entry
  releaseTag: string
  index: number
  total: number
  move: (index: number) => void
  /** which of its clips and pictures is showing */
  item: number
} & Omit<Parameters<typeof EntryGallery>[0], "item">) {
  const [open, setOpen] = useState(false)
  const first = gallery.slides[gallery.start]
  const preview = gallery.count > 0 && first ? stillOf(first) : undefined
  return (
    <details
      id={`${releaseTag}-${entry.slug}`}
      name={`changes-${releaseTag}`}
      className="group/entry scroll-mt-24 border-t"
      onToggle={(event) => setOpen(event.currentTarget.open)}
    >
      <summary className="flex cursor-pointer list-none items-center gap-3 py-4 focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary sm:gap-4 [&::-webkit-details-marker]:hidden">
        {preview && <Thumb src={preview} className="hidden aspect-video w-24 shrink-0 object-cover sm:block" />}
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
            <h3 className="font-display text-xl leading-tight font-semibold sm:text-2xl">{entry.title}</h3>
            <KindBadge kind={entry.kind} />
          </div>
          <p className="mt-1 line-clamp-1 text-sm leading-relaxed text-muted-foreground group-open/entry:line-clamp-none">
            {entry.summary}
          </p>
        </div>
        <CaretDownIcon
          aria-hidden="true"
          className="size-4 shrink-0 text-primary transition-transform group-open/entry:rotate-180 motion-reduce:transition-none"
        />
      </summary>
      {open && (
        <div className="pb-6">
          <nav
            aria-label="Browse changes"
            className="mb-4 flex flex-wrap items-center justify-between gap-2 border-y py-2"
          >
            <span className="font-mono text-xs text-muted-foreground">
              Change {index + 1} of {total}
            </span>
            <div className="flex gap-1">
              <Button variant="ghost" size="sm" disabled={index === 0} onClick={() => move(index - 1)}>
                <ArrowLeftIcon />
                Previous change
              </Button>
              <Button variant="outline" size="sm" disabled={index === total - 1} onClick={() => move(index + 1)}>
                Next change
                <ArrowRightIcon />
              </Button>
            </div>
          </nav>
          <EntryGallery item={item} {...gallery} />
          {entry.body && (
            <details className="group mt-4 border-t pt-3">
              <summary className="flex cursor-pointer list-none items-center gap-2 py-2 text-sm text-primary [&::-webkit-details-marker]:hidden">
                <CaretDownIcon className="group-open:rotate-180" />
                The full details
              </summary>
              <div className="max-w-prose">
                <Details body={entry.body} />
              </div>
            </details>
          )}
          <Button variant="link" size="sm" asChild className="mt-3 px-0 text-muted-foreground">
            <a href={itemHash(releaseTag, entry.slug, item)}>
              {item > 0 ? "Link to this picture" : "Link to this change"} <ArrowRightIcon />
            </a>
          </Button>
          {entry.layoutComparison && (
            <details className="group mt-3 border-t border-dashed pt-3">
              <summary
                className={cn(
                  buttonVariants({ variant: "ghost", size: "sm" }),
                  "cursor-pointer list-none gap-2 px-0 text-muted-foreground hover:bg-transparent [&::-webkit-details-marker]:hidden"
                )}
              >
                <CaretDownIcon className="group-open:rotate-180" />
                Compare changelog layouts<span className="sr-only">: {entry.title}</span>
              </summary>
              <p className="mt-3 max-w-prose text-xs leading-relaxed text-muted-foreground">
                {entry.layoutComparison.caption}
              </p>
              <Screens
                shots={[
                  { url: entry.layoutComparison.before, caption: `Before: old changelog layout — ${entry.title}` },
                  { url: entry.layoutComparison.after, caption: `After: new changelog layout — ${entry.title}` },
                ]}
                large
              />
            </details>
          )}
        </div>
      )}
    </details>
  )
}

/** The site's shared shadcn Card primitives, styled with Signal's rules instead of nested frames. */
export function ReleaseCard({ release, latest = false }: { release: Release; latest?: boolean }) {
  const { tag } = release
  const all = useMemo(() => KINDS.flatMap((k) => release.entries.filter((e) => e.kind === k)), [release])
  const filmed = useMemo(() => all.filter((e) => (e.videos?.length ?? 0) > 0), [all])
  // "With footage" leaves only the changes that have a clip to watch
  const [footage, setFootage] = useState(false)
  const entries = footage ? filmed : all
  // every clip and picture in the release in the order they're browsed, and where each change's begin
  const { slides, starts } = useMemo(() => {
    const list: Slide[] = []
    const first: number[] = []
    entries.forEach((entry, entryIndex) => {
      first.push(list.length)
      for (const [item, m] of mediaOf(entry).entries()) list.push({ ...m, entry, entryIndex, item, flat: list.length })
    })
    return { slides: list, starts: first }
  }, [entries])
  const clips = useMemo(() => slides.filter((s) => s.kind === "video"), [slides])

  // The clip or picture being looked at, by its change. A link can name one (#v2.1.0-fire-and-smoke/3).
  const [at, setAt] = useState<{ slug: string; item: number } | null>(() => {
    if (typeof window === "undefined") return null
    const { id, item } = parseHash(window.location.hash)
    const entry = all.find((e) => id === `${tag}-${e.slug}`)
    return entry ? { slug: entry.slug, item } : null
  })
  // the full screen: over every clip and picture, or as the reel over the clips alone
  const [theatre, setTheatre] = useState<{ index: number; reel: boolean; from: number } | null>(null)

  const move = (index: number) => {
    const target = document.getElementById(`${tag}-${entries[index].slug}`)
    if (!(target instanceof HTMLDetailsElement)) return
    target.open = true
    target.querySelector("summary")?.focus({ preventScroll: true })
    target.scrollIntoView({ behavior: "instant", block: "start" })
  }
  /** Turn to a clip or picture, opening its change if that isn't the one being read (`from`). */
  const browse = (flat: number, from: number) => {
    const slide = slides[flat]
    if (!slide) return
    setAt({ slug: slide.entry.slug, item: slide.item })
    // the address always names what's showing, so it can be shared; it's replaced, not added to, so Back still
    // leaves the page rather than stepping back through every picture
    window.history.replaceState(window.history.state, "", itemHash(tag, slide.entry.slug, slide.item))
    if (slide.entryIndex !== from) move(slide.entryIndex)
  }
  const shown = theatre?.reel ? clips : slides
  const close = () => {
    if (!theatre) return
    const slide = shown[theatre.index]
    const { from } = theatre
    setTheatre(null)
    // once the dialog has handed the focus back: the page picks up where the full screen left off
    if (slide) setTimeout(() => browse(slide.flat, from))
  }
  return (
    <section id={tag} className="scroll-mt-24 border-t border-primary/30">
      <Card className="gap-0 overflow-visible bg-transparent py-0 ring-0">
        <CardHeader className="gap-4 px-0 pt-6 pb-8">
          <div className="flex flex-wrap items-center gap-x-4 gap-y-2">
            <span className="font-mono text-xs tracking-wider text-primary">{tag}</span>
            {latest && (
              <Badge variant="outline" className="border-primary/40 text-primary">
                Latest
              </Badge>
            )}
            <span className="text-xs text-muted-foreground">{formatDate(release.date)}</span>
            <Button variant="ghost" size="sm" asChild className="ml-auto h-auto px-0 text-xs text-muted-foreground">
              <a href={release.url}>
                Release on GitHub <ArrowSquareOutIcon />
              </a>
            </Button>
          </div>
          <h2 className="max-w-2xl font-display text-4xl leading-none font-bold uppercase sm:text-5xl">
            {release.name}
          </h2>
          {release.summary && !release.entries.some((e) => e.summary === release.summary) && (
            <p className="max-w-2xl text-base leading-relaxed text-muted-foreground">{release.summary}</p>
          )}
        </CardHeader>
        <CardContent className="px-0">
          <div
            className="mb-4 flex flex-wrap items-center gap-x-5 gap-y-2 font-mono text-xs text-muted-foreground"
            aria-label="Changes in this release"
          >
            {KINDS.map((kind) => {
              const count = entries.filter((e) => e.kind === kind).length
              return (
                count > 0 && (
                  <span key={kind}>
                    {count} {KIND_LABELS[kind].toLowerCase()}
                  </span>
                )
              )
            })}
            <div className="-ml-2 flex flex-wrap items-center gap-1 sm:ml-auto">
              {filmed.length > 0 && filmed.length < all.length && (
                <Button
                  variant={footage ? "outline" : "ghost"}
                  size="sm"
                  aria-pressed={footage}
                  onClick={() => setFootage(!footage)}
                  className={cn(footage && "border-primary/40 text-primary")}
                >
                  <FilmStripIcon />
                  With footage
                  <span className="font-mono text-xs text-muted-foreground">{filmed.length}</span>
                </Button>
              )}
              {clips.length > 1 && (
                <Button variant="ghost" size="sm" onClick={() => setTheatre({ index: 0, reel: true, from: -1 })}>
                  <PlayIcon />
                  Watch the reel
                  <span className="font-mono text-xs text-muted-foreground">{clips.length}</span>
                </Button>
              )}
              {entries.length > 0 && (
                <Button variant="ghost" size="sm" onClick={() => move(0)} className="text-primary">
                  Browse changes <ArrowRightIcon />
                </Button>
              )}
            </div>
          </div>
          {entries.map((e, index) => (
            <EntryBlock
              key={e.slug}
              entry={e}
              releaseTag={tag}
              index={index}
              total={entries.length}
              move={move}
              slides={slides}
              start={starts[index]}
              count={(starts[index + 1] ?? slides.length) - starts[index]}
              item={
                at?.slug === e.slug ? Math.min(at.item, (starts[index + 1] ?? slides.length) - starts[index] - 1) : 0
              }
              browse={(flat) => browse(flat, index)}
              open={(flat) => setTheatre({ index: flat, reel: false, from: index })}
            />
          ))}
          {theatre && (
            <Theatre
              tag={tag}
              slides={shown}
              index={theatre.index}
              reel={theatre.reel}
              onIndex={(i) => setTheatre({ ...theatre, index: Math.min(Math.max(i, 0), shown.length - 1) })}
              onClose={close}
            />
          )}
        </CardContent>
      </Card>
    </section>
  )
}

/** The front page's look at the latest release, linking to the full changelog. */
export function WhatsNew() {
  const latest = releases[0]
  if (!latest) return null
  // a picture from the latest release that has one
  const pictured = releases.find((r) => screenshotsOf(r).length > 0)
  const shot = pictured ? screenshotsOf(pictured)[0] : undefined
  return (
    <section id="whats-new" className="mx-auto max-w-6xl scroll-mt-16 px-4 pt-4 pb-20 sm:px-6">
      <SectionLabel>What's new</SectionLabel>
      <div className="mt-2 grid items-start gap-8 lg:grid-cols-[1fr_1.1fr]">
        <div>
          <h2 className="text-3xl font-semibold">
            <span className="mr-3 font-mono text-xl text-primary">{latest.tag}</span>
            {latest.name}
          </h2>
          <p className="mt-1 text-sm text-muted-foreground">{formatDate(latest.date)}</p>
          <p className="mt-4 text-base leading-relaxed text-muted-foreground">{latest.summary}</p>
          <ul className="mt-5 space-y-2">
            {latest.entries.slice(0, 3).map((e) => (
              <li key={e.slug} className="flex items-start gap-2 text-sm">
                <KindBadge kind={e.kind} />
                <a href={`/changelog/#${latest.tag}`} className="hover:text-primary">
                  {e.title}
                </a>
              </li>
            ))}
          </ul>
          <div className="mt-6 flex flex-wrap items-center gap-x-5 gap-y-2">
            <Button variant="outline" asChild>
              <a href="/changelog/">
                The full changelog
                <ArrowRightIcon />
              </a>
            </Button>
            {releases.slice(1, 3).map((r) => (
              <a
                key={r.tag}
                href={`/changelog/#${r.tag}`}
                className="text-sm text-muted-foreground hover:text-foreground"
              >
                <span className="font-mono text-xs">{r.tag}</span> {r.name}
              </a>
            ))}
          </div>
        </div>
        {shot && (
          <a href={`/changelog/#${pictured?.tag ?? latest.tag}`} className="block">
            <img
              src={shot.url}
              // the caption below names the link; screen readers needn't hear it twice
              alt=""
              loading="lazy"
              className="aspect-video w-full object-cover ring-1 ring-white/10"
            />
            <span className="mt-1.5 block text-xs text-muted-foreground">
              {/* from an earlier release when the latest has no pictures: say which */}
              {pictured && pictured !== latest && `${pictured.tag} ${pictured.name}: `}
              {shot.caption}
            </span>
          </a>
        )}
      </div>
    </section>
  )
}
