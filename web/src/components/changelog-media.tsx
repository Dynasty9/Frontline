// What a change has to show, and the stage it's browsed on: clips, before and after pairs and pictures, stepped
// through with the arrows at its sides, the arrow keys or a finger. The Updates page uses the stage twice: in line
// under a change, and filling the screen (the theatre, and the reel that plays a release's clips back to back).
import { ArrowLeftIcon, ArrowRightIcon, ArrowsOutIcon } from "@phosphor-icons/react"
import { type ReactNode, useEffect, useId, useLayoutEffect, useRef, useState } from "react"
import { Button } from "@/components/ui/button"
import { useInView } from "@/hooks/use-in-view"
import { useReducedMotion } from "@/hooks/use-reduced-motion"
import { type Media, stillOf, thumbnail } from "@/lib/changelog"
import { saveData } from "@/lib/media"
import { cn } from "@/lib/utils"

/** A picture in a list or a strip: its small copy (a few KB, not the full screenshot), or the picture where there's none. */
export function Thumb({ src, className }: { src: string; className?: string }) {
  const [failed, setFailed] = useState(false)
  return (
    <img
      src={failed ? src : thumbnail(src)}
      alt=""
      loading="lazy"
      decoding="async"
      onError={() => setFailed(true)}
      className={className}
    />
  )
}

/**
 * How a clip or picture is being shown: under its change, filling the screen, as one clip of the reel, or as one
 * change of a release's preview (a frame of its own shape, no controls: the preview turns to the next by itself).
 */
export type Showing = "inline" | "theatre" | "reel" | "preview"

/** The longest the preview stays on one clip before moving on to the next change. */
const PREVIEW_SECONDS = 8

// in line a picture keeps to a comfortable height; on the full screen it takes what the header and caption leave
const FRAME: Record<Showing, string> = {
  inline: "max-h-[460px]",
  theatre: "max-h-[calc(100svh-11rem)]",
  reel: "max-h-[calc(100svh-11rem)]",
  // every change in the same frame; a sheet of another shape is shown whole inside it rather than cropped
  preview: "aspect-video bg-black/40",
}

const isGif = (url: string) => /\.gif(?:[?#]|$)/i.test(url)

/** How long the reel holds a GIF, which never says it has ended. */
const GIF_SECONDS = 6

type Playback = {
  showing: Showing
  /** the reel: play once and say when it's over, rather than looping */
  onEnded?: () => void
  /** the reel's own pause */
  paused?: boolean
}

function Gif({ video, showing, onEnded, paused }: { video: Extract<Media, { kind: "video" }> } & Playback) {
  const [ref, inView] = useInView<HTMLElement>({ threshold: 0.2 })
  const reduced = useReducedMotion()
  const [playing, setPlaying] = useState<boolean | null>(null)
  const reel = showing === "reel" || showing === "preview"
  const active = reel ? !paused : inView && (playing ?? (!reduced && !saveData()))

  useEffect(() => {
    if (!reel || paused || !onEnded) return
    const timer = setTimeout(onEnded, GIF_SECONDS * 1000)
    return () => clearTimeout(timer)
  }, [reel, paused, onEnded])

  return (
    <figure ref={ref}>
      <img
        data-frame
        src={active ? video.url : video.poster}
        alt={video.caption}
        loading="lazy"
        className={cn(
          "aspect-video w-full object-contain ring-1 ring-white/10",
          showing !== "inline" && FRAME[showing]
        )}
      />
      {showing === "inline" && (
        <figcaption className="mt-1.5 flex items-center justify-between gap-3 text-xs text-muted-foreground">
          {video.caption}
          <Button
            variant="outline"
            size="sm"
            onClick={() => setPlaying(!active)}
            aria-label={`${active ? "Pause" : "Play"} animation: ${video.caption}`}
          >
            {active ? "Pause animation" : "Play animation"}
          </Button>
        </figcaption>
      )}
    </figure>
  )
}

function Video({ video, showing, onEnded, paused }: { video: Extract<Media, { kind: "video" }> } & Playback) {
  const [ref, inView] = useInView<HTMLVideoElement>({ threshold: 0.2 })
  const reduced = useReducedMotion()
  // the reel and the preview play each clip once and move on
  const reel = showing === "reel" || showing === "preview"
  const preview = showing === "preview"

  // Native controls express a choice; observer-driven events must not overwrite it.
  const intent = useRef<boolean | null>(null)
  const automatic = useRef({ play: 0, pause: 0 })
  const inline = showing === "inline"

  useEffect(() => {
    const el = ref.current
    if (!el) return
    // Explicit inline Play also works with reduced motion or Save-Data.
    const allowed = inline ? (intent.current ?? (!reduced && !saveData())) : !reduced && !saveData()
    const play = reel ? !paused : inView && allowed
    if (play) {
      if (inline && el.paused) automatic.current.play++
      el.play().catch(() => {
        if (inline) automatic.current.play = Math.max(0, automatic.current.play - 1)
      })
    } else if (!el.paused) {
      if (inline) automatic.current.pause++
      el.pause()
    }
  }, [inView, reduced, ref, reel, paused, inline])

  return (
    <figure>
      <video
        ref={ref}
        data-frame
        loop={!reel}
        onPlay={
          inline
            ? () => {
                if (automatic.current.play) automatic.current.play--
                else intent.current = true
              }
            : undefined
        }
        onPause={
          inline
            ? () => {
                if (automatic.current.pause) automatic.current.pause--
                else intent.current = false
              }
            : undefined
        }
        onEnded={onEnded}
        onTimeUpdate={
          preview ? (event) => event.currentTarget.currentTime >= PREVIEW_SECONDS && onEnded?.() : undefined
        }
        src={video.url}
        poster={video.poster}
        controls={!preview}
        playsInline
        muted
        preload="none"
        // the preview names the change beside the clip; there the clip is only its picture
        aria-label={preview ? undefined : video.caption}
        aria-hidden={preview || undefined}
        tabIndex={preview ? -1 : undefined}
        className={cn(
          "aspect-video w-full object-contain ring-1 ring-white/10",
          showing !== "inline" && FRAME[showing]
        )}
      >
        {!preview && <a href={video.url}>Watch: {video.caption}</a>}
      </video>
      {showing === "inline" && (
        <figcaption className="mt-1.5 text-xs text-muted-foreground">{video.caption}</figcaption>
      )}
    </figure>
  )
}

/**
 * The same view before and after a change, one over the other, with a divider to drag between them: "before" to
 * its left, "after" to its right, both labelled the same way on every comparison. The divider is a slider, so the
 * arrow keys move it too; only its handle takes a finger, which leaves the rest of the picture for swiping on.
 */
export function Compare({
  before,
  after,
  caption,
  showing = "inline",
}: {
  before: string
  after: string
  caption: string
  showing?: Showing
}) {
  const [at, setAt] = useState(50)
  const frame = useRef<HTMLDivElement>(null)
  const id = useId()
  const drag = (clientX: number) => {
    const box = frame.current?.getBoundingClientRect()
    if (box && box.width > 0) setAt(Math.round(Math.min(100, Math.max(0, ((clientX - box.left) / box.width) * 100))))
  }
  const label =
    "pointer-events-none absolute bottom-2 bg-background/85 px-1.5 py-0.5 font-mono text-[10px] tracking-widest text-foreground uppercase transition-opacity motion-reduce:transition-none"
  return (
    <figure>
      {/* shrinks to the picture, so the divider and the labels stay on it however it's letterboxed */}
      <div ref={frame} data-frame className="relative mx-auto w-fit max-w-full select-none">
        <img
          src={after}
          alt={`After: ${caption}`}
          loading="lazy"
          draggable={false}
          className={cn("block w-auto max-w-full", FRAME[showing])}
        />
        <img
          src={before}
          alt={`Before: ${caption}`}
          loading="lazy"
          draggable={false}
          className="absolute inset-0 size-full object-fill"
          style={{ clipPath: `inset(0 ${100 - at}% 0 0)` }}
        />
        <span aria-hidden="true" className={cn(label, "left-2", at < 14 && "opacity-0")}>
          Before
        </span>
        <span aria-hidden="true" className={cn(label, "right-2", at > 86 && "opacity-0")}>
          After
        </span>
        <input
          id={id}
          type="range"
          min={0}
          max={100}
          value={at}
          onChange={(event) => setAt(Number(event.target.value))}
          aria-label={`Before and after: ${caption}`}
          aria-valuetext={`${at}% before, ${100 - at}% after`}
          className="peer pointer-events-none absolute inset-x-0 bottom-0 h-px opacity-0"
        />
        <div
          data-compare-handle
          className="group absolute inset-y-0 w-11 -translate-x-1/2 cursor-ew-resize touch-none peer-focus-visible:[&>span:last-child]:outline-2"
          style={{ left: `${at}%` }}
          onPointerDown={(event) => {
            event.currentTarget.setPointerCapture(event.pointerId)
            drag(event.clientX)
          }}
          onPointerMove={(event) => event.currentTarget.hasPointerCapture(event.pointerId) && drag(event.clientX)}
        >
          <span className="absolute inset-y-0 left-1/2 w-px -translate-x-1/2 bg-primary" />
          <span className="absolute top-1/2 left-1/2 flex h-9 w-6 -translate-1/2 items-center justify-center gap-0.5 bg-primary text-primary-foreground outline-offset-2 outline-primary">
            <span className="h-3 w-px bg-current" />
            <span className="h-3 w-px bg-current" />
          </span>
        </div>
      </div>
      {showing === "inline" && <figcaption className="mt-1.5 text-xs text-muted-foreground">{caption}</figcaption>}
    </figure>
  )
}

/** One clip, comparison or picture, as it's shown in each place. */
export function MediaView({ item, onOpen, ...playback }: { item: Media; onOpen?: () => void } & Playback) {
  const { showing } = playback
  if (item.kind === "video")
    return isGif(item.url) ? <Gif video={item} {...playback} /> : <Video video={item} {...playback} />
  if (item.kind === "compare")
    return <Compare before={item.before} after={item.url} caption={item.caption} showing={showing} />
  const picture = (
    <img
      data-frame
      src={item.url}
      alt={showing === "preview" ? "" : item.caption}
      loading="lazy"
      className={cn("mx-auto w-full object-contain", FRAME[showing])}
    />
  )
  return (
    <figure>
      {onOpen ? (
        <button
          type="button"
          onClick={onOpen}
          className="block w-full cursor-zoom-in bg-background focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-primary"
          aria-label={`Enlarge: ${item.caption}`}
        >
          {picture}
        </button>
      ) : (
        picture
      )}
      {showing === "inline" && item.caption && (
        <figcaption className="mt-1.5 text-xs text-muted-foreground">{item.caption}</figcaption>
      )}
    </figure>
  )
}

/** A finger has to travel this far sideways, or a fifth of the stage, to turn the page. */
const SWIPE = 48
/** The gap between the picture and the next one sliding in beside it. */
const GAP = 16
/** How long the page takes to finish turning once the finger lifts. */
const SLIDE_MS = 180

const ARROW =
  "absolute top-1/2 z-10 flex size-10 -translate-y-1/2 items-center justify-center bg-background/80 text-foreground ring-1 ring-white/15 backdrop-blur-sm transition-opacity hover:bg-background hover:text-primary focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-primary disabled:pointer-events-none disabled:opacity-0 motion-reduce:transition-none sm:size-11 [&>svg]:size-5"

/** Where the arrow keys already mean something: typing, a slider, a focused player (they seek it), a menu. */
const KEYS_TAKEN = "input, textarea, select, video, [contenteditable], [role=menu]"

/**
 * The picture being looked at, and the ways to turn to the one before or after it: the arrows at its sides, the
 * left and right keys, and a finger, which the picture follows while the next one slides in beside it.
 */
export function Stage({
  item,
  prev,
  next,
  prevLabel = "Previous image or video",
  nextLabel = "Next image or video",
  onStep,
  onOpen,
  keys,
  className,
  children,
  ...playback
}: {
  item: Media
  /** what's either side, if anything: shown sliding in, and fetched ahead so turning to it shows no gap */
  prev?: Media
  next?: Media
  prevLabel?: string
  nextLabel?: string
  onStep: (direction: -1 | 1) => void
  /** in line: open this one on the full screen */
  onOpen?: () => void
  /** "page": the keys browse from anywhere on the page outside a dialog. "dialog": from inside this one. */
  keys: "page" | "dialog" | "none"
  className?: string
  /** laid over the picture, inside the stage, so a finger that lands on it can still turn the page */
  children?: ReactNode
} & Playback): ReactNode {
  const stage = useRef<HTMLDivElement>(null)
  const track = useRef<HTMLDivElement>(null)
  const touch = useRef<{ x: number; y: number; sideways: boolean | null } | null>(null)
  const swiped = useRef(false)
  const showed = useRef(item.url)
  const turning = useRef<ReturnType<typeof setTimeout>>(undefined)
  const [height, setHeight] = useState(0)
  const reduced = useReducedMotion()

  useEffect(() => {
    if (keys === "none") return
    const onKey = (event: KeyboardEvent) => {
      if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return
      if (event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
      const target = event.target instanceof Element ? event.target : null
      if (target?.closest(KEYS_TAKEN)) return
      // one stage answers a key: the page's while nothing is open over it, a dialog's own while it is
      const dialog = stage.current?.closest("[role=dialog]")
      if (keys === "page" ? document.querySelector("[role=dialog]") : !dialog) return
      const direction = event.key === "ArrowLeft" ? -1 : 1
      if (!(direction < 0 ? prev : next)) return
      event.preventDefault()
      onStep(direction)
    }
    window.addEventListener("keydown", onKey)
    return () => window.removeEventListener("keydown", onKey)
  }, [keys, prev, next, onStep])

  // The arrows sit level with the middle of the picture, not of the picture and its caption, however tall each is.
  // Measured after every render, since any of them may have changed the picture.
  useEffect(() => {
    const frame = stage.current?.querySelector("[data-frame]")
    if (!frame) return
    const measure = () => setHeight(frame.clientHeight)
    measure()
    const observer = new ResizeObserver(measure)
    observer.observe(frame)
    return () => observer.disconnect()
  })

  // a new picture starts where it belongs, whatever the last one was doing when it left
  useLayoutEffect(() => {
    if (showed.current === item.url) return
    showed.current = item.url
    clearTimeout(turning.current)
    const el = track.current
    if (!el) return
    el.style.transition = "none"
    el.style.transform = ""
  })
  useEffect(() => () => clearTimeout(turning.current), [])

  const slide = (x: number, animate: boolean) => {
    const el = track.current
    if (!el) return
    el.style.transition = animate && !reduced ? `transform ${SLIDE_MS}ms ease-out` : "none"
    el.style.transform = x ? `translateX(${x}px)` : ""
  }

  const middle = height > 0 ? { top: height / 2 } : undefined
  const peek = "pointer-events-none absolute top-0 w-full object-contain"
  return (
    <div
      ref={stage}
      className={cn("relative touch-pan-y overflow-x-clip", className)}
      onTouchStart={(event) => {
        swiped.current = false
        const t = event.touches[0]
        const on = event.target instanceof Element ? event.target : null
        // a player's own controls along its bottom edge, and a comparison's divider, are dragged sideways too
        const video = on instanceof HTMLVideoElement ? on : null
        const taken =
          (video?.controls && t.clientY > video.getBoundingClientRect().bottom - 56) ||
          on?.closest("[data-compare-handle]")
        touch.current = event.touches.length === 1 && !taken ? { x: t.clientX, y: t.clientY, sideways: null } : null
      }}
      onTouchMove={(event) => {
        const from = touch.current
        const t = event.touches[0]
        if (!from || !t || from.sideways === false) return
        const dx = t.clientX - from.x
        const dy = t.clientY - from.y
        // the first few pixels say whether this finger is turning the page or scrolling it
        if (from.sideways === null) {
          if (Math.abs(dx) < 8 && Math.abs(dy) < 8) return
          from.sideways = Math.abs(dx) > Math.abs(dy)
          if (!from.sideways) return
        }
        // with nothing that way, it gives a little and springs back
        slide((dx < 0 ? next : prev) ? dx : dx * 0.25, false)
      }}
      onTouchEnd={(event) => {
        const from = touch.current
        touch.current = null
        const t = event.changedTouches[0]
        if (!from || !t || from.sideways === false) return
        const dx = t.clientX - from.x
        const dy = t.clientY - from.y
        const width = stage.current?.clientWidth ?? 0
        const far = Math.abs(dx) >= Math.min(SWIPE, width / 5 || SWIPE) && Math.abs(dx) > Math.abs(dy) * 1.5
        const direction = dx < 0 ? 1 : -1
        if (!far || !(direction > 0 ? next : prev)) return slide(0, true)
        swiped.current = true
        if (reduced || width === 0) return onStep(direction)
        slide(-direction * (width + GAP), true)
        turning.current = setTimeout(() => onStep(direction), SLIDE_MS)
      }}
      onTouchCancel={() => {
        touch.current = null
        slide(0, true)
      }}
      // a swipe that ends on a picture mustn't also enlarge it
      onClickCapture={(event) => {
        if (!swiped.current) return
        swiped.current = false
        event.preventDefault()
        event.stopPropagation()
      }}
    >
      <div ref={track} className="relative will-change-transform">
        <MediaView
          key={item.url}
          item={item}
          onOpen={item.kind === "image" && playback.showing === "inline" ? onOpen : undefined}
          {...playback}
        />
        {/* Its neighbours wait just out of sight either side: there when a finger drags them in, and already
            fetched when an arrow turns to them. A visitor saving data fetches only what they ask to see. */}
        {height > 0 && !saveData() && (
          <>
            {prev && (
              <img
                src={stillOf(prev)}
                alt=""
                aria-hidden="true"
                className={peek}
                style={{ height, right: "100%", marginRight: GAP }}
              />
            )}
            {next && (
              <img
                src={stillOf(next)}
                alt=""
                aria-hidden="true"
                className={peek}
                style={{ height, left: "100%", marginLeft: GAP }}
              />
            )}
          </>
        )}
      </div>
      {children}
      <button
        type="button"
        style={middle}
        className={cn(ARROW, "left-2")}
        disabled={!prev}
        onClick={() => onStep(-1)}
        aria-label={prevLabel}
      >
        <ArrowLeftIcon aria-hidden="true" />
      </button>
      <button
        type="button"
        style={middle}
        className={cn(ARROW, "right-2")}
        disabled={!next}
        onClick={() => onStep(1)}
        aria-label={nextLabel}
      >
        <ArrowRightIcon aria-hidden="true" />
      </button>
      {onOpen && (
        <button
          type="button"
          onClick={onOpen}
          className={cn(ARROW, "top-2 right-2 size-9 translate-y-0 sm:size-9 [&>svg]:size-4")}
          aria-label="Open on the full screen"
        >
          <ArrowsOutIcon aria-hidden="true" />
        </button>
      )}
    </div>
  )
}
