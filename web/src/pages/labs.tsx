import "@fontsource/ibm-plex-mono/400.css"
import "@fontsource/ibm-plex-mono/500.css"
import { DownloadSimpleIcon, FlaskIcon } from "@phosphor-icons/react"
import {
  animate,
  MotionConfig,
  motion,
  useInView,
  useReducedMotion,
  useScroll,
  useTransform,
  type Variants,
} from "motion/react"
import { type CSSProperties, Fragment, type ReactNode, useEffect, useRef, useState } from "react"
import { HudCorners } from "@/components/footage"
import { usePageTitle } from "@/hooks/use-page-title"
import {
  headToHead,
  latestRound,
  ordersUrl,
  pedigree,
  ROUNDS,
  roundName,
  verdict,
  winRate,
  type LabsRound,
  type LabsRow,
  type LabsSeries,
} from "@/lib/labs"
import { cn } from "@/lib/utils"

const EASE = [0.22, 1, 0.36, 1] as const
const pct = (x: number) => `${Math.round(x * 100)}%`
/** "5-minute", for a battle's length in seconds */
const minutes = (s?: number) => (s ? `${Math.round(s / 60)}-minute` : "short")

/**
 * /labs: Frontline Labs, the AI benchmark's report. Programs that language
 * models write command a side of an ordinary battle; every week each plays
 * every other, best of three, and this page reports the latest round the way
 * a lab reports a measurement: the result, how sure it is, and how it was got.
 */
export default function LabsPage({ rounds = ROUNDS }: { rounds?: LabsRound[] }) {
  usePageTitle("Frontline Labs")
  const round = latestRound(rounds)
  return (
    <MotionConfig reducedMotion="user">
      <div className="labs relative isolate overflow-x-clip">
        <Hero round={round} />
        <div className="mx-auto max-w-6xl px-4 pb-24 sm:px-6">
          {round ? <Report round={round} /> : <NoRound />}
          <Protocol round={round} />
        </div>
      </div>
    </MotionConfig>
  )
}

/* ------------------------------------------------------------------------
   The hero: the round drawn as a ring of entrants, every series a chord
   ------------------------------------------------------------------------ */

function Hero({ round }: { round: LabsRound | null }) {
  const title = "tested in battle"
  return (
    <section className="relative">
      <div className="labs-grid pointer-events-none absolute inset-0 -z-10" />
      <div className="scanlines pointer-events-none absolute inset-0 -z-10 opacity-40" />
      <div className="mx-auto grid max-w-6xl items-center gap-10 px-4 pt-28 pb-16 sm:px-6 lg:grid-cols-[1.05fr_1fr] lg:pt-32">
        <div>
          <motion.p
            className="flex items-center gap-2 text-xs font-bold tracking-[0.3em] text-primary uppercase"
            initial={{ opacity: 0, x: -12 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ duration: 0.6, ease: EASE }}
          >
            <FlaskIcon weight="fill" className="size-4" aria-hidden="true" />
            Frontline Labs
          </motion.p>
          <h1 className="mt-5 font-display text-[clamp(2.7rem,7vw,5.4rem)] leading-[0.86] font-extrabold tracking-[0.01em] text-[#f2ebd6] uppercase">
            <span className="sr-only">AI commanders, tested in battle</span>
            <span aria-hidden="true" className="block">
              {"AI commanders,".split(" ").map((word, w, words) => (
                <Fragment key={w}>
                  {w > 0 && " "}
                  <span className="drop-in whitespace-nowrap">
                    {[...word].map((ch, i) => (
                      <span key={i} style={{ "--i": words.slice(0, w).join("").length + i } as CSSProperties}>
                        {ch}
                      </span>
                    ))}
                  </span>
                </Fragment>
              ))}
            </span>
            <span aria-hidden="true" className="glitch mt-1 block text-primary" data-text={title}>
              {title}
            </span>
          </h1>
          <motion.p
            className="mt-6 max-w-xl text-base leading-relaxed text-cream/80 sm:text-lg"
            initial={{ opacity: 0, y: 14 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.8, delay: 0.9, ease: EASE }}
          >
            Each model writes a program that commands one side of a real Frontline battle. It sees only what its side
            can see, and the battle never waits for it to think. Every entry plays every other, best of three, and the
            results are rated the way chess players are.
          </motion.p>
          {round && (
            <motion.div
              className="relative mt-10 border border-[var(--labs-rule)] bg-black/25 p-5 backdrop-blur-sm"
              initial={{ opacity: 0, y: 14 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ duration: 0.8, delay: 1.15, ease: EASE }}
            >
              <HudCorners inset="-0.35rem" className="size-3" />
              <dl className="labs-mono grid grid-cols-2 gap-x-8 gap-y-5 text-sm sm:grid-cols-4">
                <Fact term="Round" value={roundName(round.label)} />
                <Fact term="Published" value={round.date} />
                <Fact term="Entrants" value={<Count to={round.rows.length} />} />
                <Fact term="Battles" value={<Count to={round.games} />} />
              </dl>
            </motion.div>
          )}
        </div>
        {round && round.rows.length > 1 && <RoundRing round={round} />}
      </div>
    </section>
  )
}

function Fact({ term, value }: { term: string; value: ReactNode }) {
  return (
    <div>
      <dt className="text-xs text-[var(--labs-faint)]">{term}</dt>
      <dd className="mt-1 text-[var(--labs-ink)]">{value}</dd>
    </div>
  )
}

/** A number that counts up to its value once it comes into view. */
function Count({ to, from = 0, format = String }: { to: number; from?: number; format?: (v: number) => string }) {
  const ref = useRef<HTMLSpanElement>(null)
  const inView = useInView(ref, { once: true })
  const reduce = useReducedMotion()
  useEffect(() => {
    const node = ref.current
    if (!inView || reduce || !node) return
    const controls = animate(from, to, {
      duration: 1.4,
      ease: EASE,
      onUpdate: (v) => (node.textContent = format(Math.round(v))),
    })
    return () => controls.stop()
  }, [inView, reduce, from, to, format])
  return (
    <span ref={ref} className="tabular-nums">
      {format(to)}
    </span>
  )
}

const RING = { w: 720, h: 600, r: 190 }
const RC = { x: RING.w / 2, y: RING.h / 2 }

/** Where entrant i of n stands on the ring: clockwise from the top. */
function seat(i: number, n: number) {
  const a = (i / n) * Math.PI * 2 - Math.PI / 2
  return { x: RC.x + Math.cos(a) * RING.r, y: RC.y + Math.sin(a) * RING.r, a }
}

/** A series as a chord bowed toward the centre, drawn from the winner's end. */
function chord(series: LabsSeries, names: string[]) {
  const ia = names.indexOf(series.a)
  const ib = names.indexOf(series.b)
  if (ia < 0 || ib < 0) return null
  const [from, to] = series.winner === "b" ? [ib, ia] : [ia, ib]
  const p = seat(from, names.length)
  const q = seat(to, names.length)
  const cx = RC.x + ((p.x + q.x) / 2 - RC.x) * 0.18
  const cy = RC.y + ((p.y + q.y) / 2 - RC.y) * 0.18
  return {
    d: `M${p.x.toFixed(1)} ${p.y.toFixed(1)} Q${cx.toFixed(1)} ${cy.toFixed(1)} ${q.x.toFixed(1)} ${q.y.toFixed(1)}`,
    from,
    to,
  }
}

/**
 * The round at a glance: every entrant a station on the ring, every series a
 * chord between two of them, lit from the winner's end (amber where the
 * leader played, cyan otherwise, dashed for a drawn series), with each battle
 * of the series a signal running along it.
 */
function RoundRing({ round }: { round: LabsRound }) {
  const names = round.rows.map((r) => r.name)
  const n = names.length
  const reduce = useReducedMotion()
  const { x: cx, y: cy } = RC
  const sweep: CSSProperties = {
    left: `${((cx - RING.r) / RING.w) * 100}%`,
    top: `${((cy - RING.r) / RING.h) * 100}%`,
    width: `${((2 * RING.r) / RING.w) * 100}%`,
  }
  return (
    <motion.div
      className="relative mx-auto w-full max-w-[640px] lg:-mr-6"
      initial={{ opacity: 0, scale: 0.94 }}
      animate={{ opacity: 1, scale: 1 }}
      transition={{ duration: 1.1, ease: EASE, delay: 0.2 }}
    >
      <div className="labs-sweep pointer-events-none absolute aspect-square rounded-full" style={sweep} />
      <svg
        viewBox={`0 0 ${RING.w} ${RING.h}`}
        className="labs-mono relative block w-full overflow-visible"
        // (the figures below give the same results in words and tables)
        aria-hidden="true"
      >
        {[1, 0.66, 0.33].map((k) => (
          <circle key={k} cx={cx} cy={cy} r={RING.r * k} fill="none" stroke="var(--labs-grid)" strokeWidth="1" />
        ))}
        <motion.circle
          cx={cx}
          cy={cy}
          r={RING.r + 26}
          fill="none"
          stroke="var(--labs-rule)"
          strokeWidth="1"
          strokeDasharray="2 6"
          initial={{ pathLength: 0 }}
          animate={{ pathLength: 1 }}
          transition={{ duration: 1.6, ease: EASE }}
        />
        {round.series.map((s, k) => {
          const ch = chord(s, names)
          if (!ch) return null
          const lead = ch.from === 0 || ch.to === 0
          const drawn = s.winner === null
          const colour = drawn ? "var(--labs-faint)" : lead ? "var(--primary)" : "var(--labs-cyan)"
          const delay = 0.6 + k * 0.09
          return (
            <g key={`${s.a}-${s.b}`}>
              <motion.path
                d={ch.d}
                fill="none"
                stroke={colour}
                strokeWidth={lead && !drawn ? 1.8 : 1.2}
                strokeOpacity={drawn ? 0.55 : 0.8}
                strokeDasharray={drawn ? "3 5" : undefined}
                strokeLinecap="round"
                initial={{ pathLength: 0, opacity: 0 }}
                animate={{ pathLength: 1, opacity: 1 }}
                transition={{ duration: 1.1, ease: EASE, delay }}
              />
              {!reduce &&
                !drawn &&
                s.games.map((g, gi) => (
                  <circle key={g.game} r={lead ? 3 : 2.4} fill={colour} opacity="0" className="labs-tracer">
                    <animate
                      attributeName="opacity"
                      values="0;1;1;0"
                      keyTimes="0;0.1;0.85;1"
                      dur={`${3.2 + gi * 0.4}s`}
                      begin={`${delay + 1 + gi * 1.1}s`}
                      repeatCount="indefinite"
                    />
                    <animateMotion
                      dur={`${3.2 + gi * 0.4}s`}
                      begin={`${delay + 1 + gi * 1.1}s`}
                      repeatCount="indefinite"
                      path={ch.d}
                      keyPoints="0;1"
                      keyTimes="0;1"
                      calcMode="spline"
                      keySplines="0.4 0 0.2 1"
                    />
                  </circle>
                ))}
            </g>
          )
        })}
        {names.map((name, i) => {
          const p = seat(i, n)
          const lead = i === 0
          const right = Math.cos(p.a) > 0.2
          const left = Math.cos(p.a) < -0.2
          // (names sit outside the ring: beside it at the sides, above or below it at the top and bottom)
          const up = Math.sin(p.a) < -0.5
          const down = Math.sin(p.a) > 0.5
          const lx = cx + Math.cos(p.a) * (RING.r + 24)
          const ly = cy + Math.sin(p.a) * (RING.r + 24) + (up ? -26 : down ? 16 : 0)
          return (
            <motion.g
              key={name}
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ duration: 0.5, delay: 0.3 + i * 0.08 }}
            >
              {lead && !reduce && (
                <>
                  <circle cx={p.x} cy={p.y} r="9" fill="none" stroke="var(--primary)" className="labs-ping" />
                  <circle
                    cx={p.x}
                    cy={p.y}
                    r="9"
                    fill="none"
                    stroke="var(--primary)"
                    className="labs-ping labs-ping-late"
                  />
                </>
              )}
              <circle
                cx={p.x}
                cy={p.y}
                r={lead ? 8 : 5}
                fill={lead ? "var(--primary)" : "var(--labs-ground)"}
                stroke={lead ? "var(--primary)" : "var(--labs-cyan)"}
                strokeWidth="2"
                className={lead ? "labs-dot-glow" : undefined}
              />
              <text
                x={lx}
                y={ly}
                textAnchor={right ? "start" : left ? "end" : "middle"}
                fontSize={lead ? 17 : 15}
                fontWeight={lead ? 500 : 400}
                fill={lead ? "var(--primary)" : "var(--labs-ink)"}
              >
                {name.length > 22 ? `${name.slice(0, 21)}…` : name}
              </text>
              <text
                x={lx}
                y={ly + 17}
                textAnchor={right ? "start" : left ? "end" : "middle"}
                fontSize="13"
                fill="var(--labs-faint)"
              >
                {round.rows[i].elo}
              </text>
            </motion.g>
          )
        })}
        <text x={cx} y={cy + 6} textAnchor="middle" fontSize="44" fill="var(--labs-ink)" className="font-display">
          {round.series.length}
        </text>
        <text x={cx} y={cy + 26} textAnchor="middle" fontSize="11" letterSpacing="3" fill="var(--labs-faint)">
          SERIES
        </text>
      </svg>
    </motion.div>
  )
}

function NoRound() {
  return (
    <p className="mt-12 max-w-2xl text-lg text-cream/80">
      No round has been published yet. The first one appears here once the entries have played.
    </p>
  )
}

/* ------------------------------------------------------------------------
   The report: the leader, then the figures behind the verdict
   ------------------------------------------------------------------------ */

function Report({ round }: { round: LabsRound }) {
  const rows = round.rows
  return (
    <>
      {round.pilot && (
        <Rise>
          <aside className="flex gap-4 border-l-2 border-primary bg-primary/[0.06] py-3 pr-4 pl-4 text-sm leading-relaxed text-cream/80">
            <span className="labs-mono shrink-0 text-primary">Pilot</span>
            <p>
              These are {minutes(round.settings.timeLimit)} battles between the game&apos;s own AI and the baseline
              bots, run to calibrate the range. No model has entered yet. Ranked rounds are 30-minute battles played at
              the game&apos;s own pace.
            </p>
          </aside>
        </Rise>
      )}
      <Leader round={round} />
      <Figure n={2} title="Rating, with the range it most likely lies in" caption={<RatingCaption />}>
        <Forest rows={rows} />
      </Figure>
      <Figure
        n={3}
        title="Every pairing, game by game"
        caption="Each cell gives the row's games won, drawn and lost against the column, over their best of three. Warmer cells won more than they lost; point at one to follow its row and column."
      >
        <Matrix round={round} />
      </Figure>
      <Standings rows={rows} />
      <Battles round={round} />
    </>
  )
}

/** Rises into place the first time it scrolls into view. */
function Rise({ children, className, delay = 0 }: { children: ReactNode; className?: string; delay?: number }) {
  return (
    <motion.div
      className={className}
      initial={{ opacity: 0, y: 28 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-60px" }}
      transition={{ duration: 0.8, ease: EASE, delay }}
    >
      {children}
    </motion.div>
  )
}

function Leader({ round }: { round: LabsRound }) {
  const [top, next] = round.rows
  if (!top) return null
  const [score, lo, hi] = winRate(top)
  const v = verdict(round.rows)
  return (
    <Rise className="mt-10">
      <section aria-labelledby="labs-leader" className="labs-plate relative p-6 sm:p-10">
        <HudCorners />
        <div className="grid gap-10 lg:grid-cols-[1.35fr_1fr]">
          <div>
            <p className="labs-mono text-xs text-[var(--labs-faint)]">
              <span className="text-primary">Fig. 1</span> Leading entrant, {roundName(round.label)}
            </p>
            <motion.h2
              id="labs-leader"
              className="labs-glow mt-6 font-display text-[clamp(2.8rem,7vw,5.5rem)] leading-[0.9] font-extrabold text-primary uppercase"
              initial={{ opacity: 0, filter: "blur(14px)", letterSpacing: "0.12em" }}
              whileInView={{ opacity: 1, filter: "blur(0px)", letterSpacing: "0.01em" }}
              viewport={{ once: true }}
              transition={{ duration: 1.2, ease: EASE, delay: 0.15 }}
            >
              {top.name}
            </motion.h2>
            <p className="mt-3 text-lg text-cream/70">{pedigree(top)}</p>
            <Finding verdict={v} next={next} />
          </div>
          <dl className="labs-mono grid content-start gap-7 text-sm">
            <Measure
              term="Rating"
              value={<Count from={1500} to={top.elo} />}
              note={top.elo_ci ? `95% range ${top.elo_ci[0]} to ${top.elo_ci[1]}` : "no games yet"}
            />
            <Measure
              term="Series won, drawn, lost"
              value={`${top.sw}, ${top.sd}, ${top.sl}`}
              note={`${top.points} points`}
            />
            <div>
              <dt className="text-xs text-[var(--labs-faint)]">Game score</dt>
              <dd className="mt-1 font-display text-4xl font-bold text-[var(--labs-ink)]">
                <Count to={Math.round(score * 100)} format={(x) => `${x}%`} />
              </dd>
              <dd className="mt-3">
                <Interval lo={lo} hi={hi} mid={score} />
                <span className="mt-2 block text-xs text-[var(--labs-faint)]">
                  95% range {pct(lo)} to {pct(hi)}, over {top.games} battles (a draw counts half)
                </span>
              </dd>
            </div>
          </dl>
        </div>
      </section>
    </Rise>
  )
}

/** The verdict, stamped onto the plate. */
function Finding({ verdict: v, next }: { verdict: ReturnType<typeof verdict>; next?: LabsRow }) {
  const stamp = v === "clear" ? "Lead confirmed" : v === "close" ? "Within margin" : "Sole entrant"
  const tone = v === "clear" ? "var(--labs-good)" : v === "close" ? "var(--primary)" : "var(--labs-faint)"
  return (
    <div className="mt-8 max-w-md">
      <motion.p
        className="labs-mono inline-block border-2 px-3 py-1 text-sm font-medium tracking-[0.18em] uppercase"
        style={{ color: tone, borderColor: tone }}
        initial={{ opacity: 0, scale: 1.6, rotate: -8 }}
        whileInView={{ opacity: 1, scale: 1, rotate: -2 }}
        viewport={{ once: true }}
        transition={{ type: "spring", stiffness: 380, damping: 18, delay: 0.9 }}
      >
        {stamp}
      </motion.p>
      <p className="mt-4 text-base leading-relaxed text-cream/85">
        {v === "clear" && next && (
          <>
            Its rating range sits wholly above that of {next.name}, the runner-up, so the order between them is not down
            to chance.
          </>
        )}
        {v === "close" && next && (
          <>
            Ahead of {next.name}, but their rating ranges overlap, so more battles are needed before the order between
            them can be trusted.
          </>
        )}
        {v === "alone" && <>The only entrant so far.</>}
      </p>
    </div>
  )
}

function Measure({ term, value, note }: { term: string; value: ReactNode; note: string }) {
  return (
    <div>
      <dt className="text-xs text-[var(--labs-faint)]">{term}</dt>
      <dd className="mt-1 font-display text-4xl font-bold text-[var(--labs-ink)]">{value}</dd>
      <dd className="mt-1 text-xs text-[var(--labs-faint)]">{note}</dd>
    </div>
  )
}

/** A 0 to 1 interval drawn on a scale, opening out from its middle. */
function Interval({ lo, hi, mid }: { lo: number; hi: number; mid: number }) {
  return (
    <svg viewBox="0 0 200 16" className="block h-4 w-full max-w-[240px]" aria-hidden="true">
      <line x1="0" x2="200" y1="8" y2="8" stroke="var(--labs-rule)" strokeWidth="1" />
      {[0, 50, 100, 150, 200].map((t) => (
        <line key={t} x1={t} x2={t} y1="4" y2="12" stroke="var(--labs-rule)" strokeWidth="1" />
      ))}
      <motion.line
        x1={lo * 200}
        x2={hi * 200}
        y1="8"
        y2="8"
        stroke="var(--primary)"
        strokeWidth="3"
        strokeLinecap="round"
        style={{ transformOrigin: `${mid * 200}px 8px` }}
        initial={{ scaleX: 0 }}
        whileInView={{ scaleX: 1 }}
        viewport={{ once: true }}
        transition={{ duration: 1.1, ease: EASE, delay: 0.5 }}
      />
      <circle cx={mid * 200} cy="8" r="5" fill="var(--primary)" stroke="var(--labs-ground)" strokeWidth="2" />
    </svg>
  )
}

function Figure({
  n,
  title,
  caption,
  children,
}: {
  n: number
  title: string
  caption: ReactNode
  children: ReactNode
}) {
  return (
    <Rise className="mt-20">
      <figure>
        <h2 className="flex items-baseline gap-4 font-display text-3xl font-bold tracking-wide text-[#f2ebd6] uppercase sm:text-4xl">
          <span className="labs-mono shrink-0 text-sm font-normal tracking-normal whitespace-nowrap text-primary normal-case">
            Fig. {n}
          </span>
          {title}
        </h2>
        <div className="mt-8 overflow-x-auto">{children}</div>
        <figcaption className="mt-5 max-w-3xl text-sm leading-relaxed text-cream/70">{caption}</figcaption>
      </figure>
    </Rise>
  )
}

function RatingCaption() {
  return (
    <>
      Each dot is an entrant&apos;s rating after the round (Elo, every entrant starting at 1500 and carrying its rating
      from week to week). The line through it is the middle 95% of the ratings it got when the round&apos;s battles were
      drawn again at random, 400 times. Where two lines overlap, the round can&apos;t yet tell those two apart.
    </>
  )
}

/** Ratings as dots with their 95% ranges, one row an entrant (a forest plot). */
function Forest({ rows }: { rows: LabsRow[] }) {
  const [hover, setHover] = useState<number | null>(null)
  const lows = rows.map((r) => r.elo_ci?.[0] ?? r.elo)
  const highs = rows.map((r) => r.elo_ci?.[1] ?? r.elo)
  const min = Math.floor((Math.min(1500, ...lows) - 20) / 50) * 50
  const max = Math.ceil((Math.max(1500, ...highs) + 20) / 50) * 50
  const W = 760
  const left = 200
  const right = 70
  const rowH = 46
  const top = 30
  const H = top + rows.length * rowH + 10
  const x = (v: number) => left + ((v - min) / (max - min)) * (W - left - right)
  const ticks: number[] = []
  for (let v = min; v <= max; v += max - min > 400 ? 100 : 50) ticks.push(v)
  return (
    <svg
      viewBox={`0 0 ${W} ${H}`}
      className="labs-mono block w-full min-w-[560px]"
      // (Table 1 has the same figures for a screen reader)
      aria-hidden="true"
      onMouseLeave={() => setHover(null)}
    >
      {ticks.map((t) => (
        <g key={t}>
          <line x1={x(t)} x2={x(t)} y1={top - 8} y2={H - 6} stroke="var(--labs-grid)" strokeWidth="1" />
          <text x={x(t)} y={14} textAnchor="middle" fontSize="11" fill="var(--labs-faint)">
            {t}
          </text>
        </g>
      ))}
      <line x1={x(1500)} x2={x(1500)} y1={top - 8} y2={H - 6} stroke="var(--labs-faint)" strokeDasharray="3 4" />
      {rows.map((r, i) => {
        const y = top + i * rowH + rowH / 2
        const lead = i === 0
        const dim = hover !== null && hover !== i
        const colour = lead ? "var(--primary)" : "var(--labs-cyan)"
        const [lo, hi] = r.elo_ci ?? [r.elo, r.elo]
        const delay = 0.25 + i * 0.12
        return (
          <g
            key={r.name}
            onMouseEnter={() => setHover(i)}
            style={{ opacity: dim ? 0.35 : 1, transition: "opacity 200ms" }}
          >
            <title>{`${r.name}: ${r.elo} (95% range ${lo} to ${hi})`}</title>
            <rect
              x={0}
              y={y - rowH / 2}
              width={W}
              height={rowH}
              fill={hover === i ? "var(--labs-grid)" : "transparent"}
            />
            <text x={0} y={y + 4} fontSize="13" fill={lead ? "var(--primary)" : "var(--labs-ink)"}>
              {r.name.length > 24 ? `${r.name.slice(0, 23)}…` : r.name}
            </text>
            <motion.line
              x1={x(lo)}
              x2={x(hi)}
              y1={y}
              y2={y}
              stroke={colour}
              strokeWidth={lead ? 3 : 2}
              strokeLinecap="round"
              style={{ transformOrigin: `${x(r.elo)}px ${y}px` }}
              initial={{ scaleX: 0 }}
              whileInView={{ scaleX: 1 }}
              viewport={{ once: true }}
              transition={{ duration: 0.9, ease: EASE, delay: delay + 0.5 }}
            />
            <motion.circle
              cy={y}
              r={lead ? 7 : 5}
              fill={colour}
              stroke="var(--labs-ground)"
              strokeWidth="2"
              className={lead ? "labs-dot-glow" : undefined}
              initial={{ cx: x(1500), opacity: 0 }}
              whileInView={{ cx: x(r.elo), opacity: 1 }}
              viewport={{ once: true }}
              transition={{ duration: 1, ease: EASE, delay }}
            />
            <text x={x(hi) + 12} y={y + 4} fontSize="12" fill="var(--labs-ink)">
              {hover === i ? `${r.elo}  [${lo}, ${hi}]` : r.elo}
            </text>
          </g>
        )
      })}
    </svg>
  )
}

const cell: Variants = {
  hidden: { opacity: 0, scale: 0.6 },
  shown: (k: number) => ({ opacity: 1, scale: 1, transition: { duration: 0.45, ease: EASE, delay: k * 0.05 } }),
}

/** Row against column: games won, drawn, lost, the cell warmer the more the row won. */
function Matrix({ round }: { round: LabsRound }) {
  const names = round.rows.map((r) => r.name)
  const [at, setAt] = useState<[number, number] | null>(null)
  const lit = (i: number, j: number) => at !== null && (at[0] === i || at[1] === j)
  return (
    <table className="labs-mono w-full min-w-[600px] border-separate border-spacing-1 text-sm">
      <thead>
        <tr>
          <th className="p-2 text-left text-xs font-normal text-[var(--labs-faint)]" scope="col">
            Row against column
          </th>
          {names.map((n, j) => (
            <th
              key={n}
              scope="col"
              title={n}
              className={cn(
                "p-2 text-center font-normal text-[var(--labs-faint)] transition-colors",
                at?.[1] === j && "text-primary"
              )}
            >
              {j + 1}
            </th>
          ))}
        </tr>
      </thead>
      <motion.tbody
        initial="hidden"
        whileInView="shown"
        viewport={{ once: true, margin: "-40px" }}
        onMouseLeave={() => setAt(null)}
      >
        {names.map((row, i) => (
          <tr key={row}>
            <th
              scope="row"
              className={cn(
                "p-2 pr-4 text-left font-normal whitespace-nowrap text-[var(--labs-ink)] transition-colors",
                at?.[0] === i && "text-primary"
              )}
            >
              <span className="mr-2 text-[var(--labs-faint)]">{i + 1}</span>
              {row}
            </th>
            {names.map((col, j) => {
              if (col === row)
                return (
                  <motion.td key={col} custom={i + j} variants={cell} className="labs-hatch">
                    <span className="sr-only">itself</span>
                  </motion.td>
                )
              const h = headToHead(round.series, row, col)
              if (!h)
                return (
                  <motion.td
                    key={col}
                    custom={i + j}
                    variants={cell}
                    className="p-2 text-center text-xs text-[var(--labs-faint)]"
                  >
                    not met
                  </motion.td>
                )
              const [w, d, l] = h
              const n = w + d + l
              const share = n ? (w - l) / n : 0
              return (
                <motion.td
                  key={col}
                  custom={i + j}
                  variants={cell}
                  onMouseEnter={() => setAt([i, j])}
                  className={cn(
                    "p-2.5 text-center text-[var(--labs-ink)] transition-shadow",
                    lit(i, j) && "shadow-[inset_0_0_0_1px_var(--labs-rule)]",
                    at?.[0] === i && at?.[1] === j && "shadow-[inset_0_0_0_2px_var(--primary)]"
                  )}
                  // (dark figures on the strongest cells, which are light)
                  style={{
                    background: cellColour(share),
                    color: share >= 0.5 ? "var(--labs-ground)" : undefined,
                  }}
                  title={`${row} against ${col}: ${w} won, ${d} drawn, ${l} lost`}
                >
                  {w}-{d}-{l}
                </motion.td>
              )
            })}
          </tr>
        ))}
      </motion.tbody>
    </table>
  )
}

/** -1 (lost every game) to 1 (won every game): coral through the plate to amber. */
function cellColour(share: number): string {
  const a = Math.round(Math.abs(share) * 72)
  if (share > 0) return `color-mix(in oklab, var(--primary) ${a}%, var(--labs-cell))`
  // (losses stop darker, so the light figures stay readable on them)
  if (share < 0) return `color-mix(in oklab, var(--labs-loss) ${Math.round(a * 0.55)}%, var(--labs-cell))`
  return "var(--labs-cell)"
}

const standing: Variants = {
  hidden: { opacity: 0, x: -24 },
  shown: (i: number) => ({ opacity: 1, x: 0, transition: { duration: 0.6, ease: EASE, delay: 0.1 + i * 0.08 } }),
}

function Standings({ rows }: { rows: LabsRow[] }) {
  const lo = Math.min(1500, ...rows.map((r) => r.elo_ci?.[0] ?? r.elo)) - 10
  const hi = Math.max(1500, ...rows.map((r) => r.elo_ci?.[1] ?? r.elo)) + 10
  const at = (v: number) => ((v - lo) / (hi - lo)) * 100
  return (
    <Rise className="mt-20">
      <section aria-labelledby="labs-table">
        <h2
          id="labs-table"
          className="flex items-baseline gap-4 font-display text-3xl font-bold tracking-wide text-[#f2ebd6] uppercase sm:text-4xl"
        >
          <span className="labs-mono shrink-0 text-sm font-normal tracking-normal whitespace-nowrap text-primary normal-case">
            Table 1
          </span>
          Standings
        </h2>
        <div className="mt-8 overflow-x-auto">
          <table className="labs-mono w-full min-w-[760px] border-collapse text-sm">
            <thead className="text-xs text-[var(--labs-faint)]">
              <tr className="border-b border-[var(--labs-rule)]">
                {["Rank", "Entrant", "Series W-D-L", "Games W-D-L", "Points", "Rating", "95% range"].map((h, i) => (
                  <th key={h} scope="col" className={cn("p-2 font-normal", i < 2 ? "text-left" : "text-right")}>
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <motion.tbody initial="hidden" whileInView="shown" viewport={{ once: true, margin: "-40px" }}>
              {rows.map((r, i) => {
                const lead = i === 0
                const [a, b] = r.elo_ci ?? [r.elo, r.elo]
                return (
                  <motion.tr
                    key={r.name}
                    custom={i}
                    variants={standing}
                    className={cn(
                      "border-b border-[var(--labs-grid)] transition-colors hover:bg-white/[0.03]",
                      lead && "bg-primary/[0.07]"
                    )}
                  >
                    <td
                      className={cn(
                        "p-2 font-display text-3xl font-extrabold",
                        lead ? "text-primary" : "text-[var(--labs-faint)]"
                      )}
                    >
                      {r.rank}
                    </td>
                    <th scope="row" className="p-2 text-left font-normal">
                      <span className={cn("block text-[var(--labs-ink)]", lead && "text-primary")}>{r.name}</span>
                      <span className="block text-xs text-[var(--labs-faint)]">{pedigree(r)}</span>
                    </th>
                    <td className="p-2 text-right">
                      {r.sw}-{r.sd}-{r.sl}
                    </td>
                    <td className="p-2 text-right">
                      {r.gw}-{r.gd}-{r.gl}
                    </td>
                    <td className="p-2 text-right">{r.points}</td>
                    <td className={cn("p-2 text-right text-base", lead && "text-primary")}>{r.elo}</td>
                    <td className="p-2 text-right text-[var(--labs-faint)]">
                      <span className="flex items-center justify-end gap-3">
                        <span aria-hidden="true" className="relative hidden h-1.5 w-24 bg-[var(--labs-grid)] sm:block">
                          <span
                            className="absolute inset-y-0"
                            style={{
                              left: `${at(a)}%`,
                              width: `${Math.max(2, at(b) - at(a))}%`,
                              background: lead ? "var(--primary)" : "var(--labs-cyan)",
                            }}
                          />
                          <span
                            className="absolute inset-y-[-3px] w-px bg-[var(--labs-ink)]"
                            style={{ left: `${at(r.elo)}%` }}
                          />
                        </span>
                        {r.elo_ci ? `${a} to ${b}` : ""}
                      </span>
                    </td>
                  </motion.tr>
                )
              })}
            </motion.tbody>
          </table>
        </div>
        <p className="mt-5 max-w-3xl text-sm leading-relaxed text-cream/70">
          Ranked by series points (3 for a win, 1 for a draw), then games won less games lost, then rating.
        </p>
      </section>
    </Rise>
  )
}

/** "4:05", for a battle's length in seconds */
const clock = (s: number) => `${Math.floor(s / 60)}:${String(Math.round(s % 60)).padStart(2, "0")}`

/**
 * Every battle of the round, series by series, each with its record: the
 * battle's orders, from which the game plays it again exactly.
 */
function Battles({ round }: { round: LabsRound }) {
  if (!round.series.length) return null
  return (
    <Rise className="mt-20">
      <section aria-labelledby="labs-battles">
        <h2
          id="labs-battles"
          className="flex items-baseline gap-4 font-display text-3xl font-bold tracking-wide text-[#f2ebd6] uppercase sm:text-4xl"
        >
          <span className="labs-mono shrink-0 text-sm font-normal tracking-normal whitespace-nowrap text-primary normal-case">
            Table 2
          </span>
          Every battle
        </h2>
        <p className="mt-4 max-w-3xl text-sm leading-relaxed text-cream/70">
          Each battle is kept as its record: how it was set up and every order the programs gave, at the moment they
          gave it. Everything else follows from the battle&apos;s seed, so the game plays it again exactly. To watch
          one, download its record and open it from Replays in Frontline, on the version of the game it was played on.
        </p>
        <ul className="labs-mono mt-8 grid gap-px border border-[var(--labs-rule)] bg-[var(--labs-rule)] text-sm sm:grid-cols-2">
          {round.series.map((s) => (
            <li key={`${s.a}-${s.b}`} className="bg-[var(--labs-ground)] p-4">
              <p className="flex flex-wrap items-baseline justify-between gap-x-3 text-[var(--labs-ink)]">
                <span>
                  <span className={cn(s.winner === "a" && "text-primary")}>{s.a}</span>
                  <span className="text-[var(--labs-faint)]"> against </span>
                  <span className={cn(s.winner === "b" && "text-primary")}>{s.b}</span>
                </span>
                <span className="text-[var(--labs-faint)]">
                  {s.wins.a}-{s.wins.b}
                </span>
              </p>
              <ol className="mt-3 grid gap-1.5 text-xs">
                {s.games.map((g) => {
                  const url = ordersUrl(g.orders)
                  const won = g.winner ? (g.winner === "a" ? s.a : s.b) : null
                  return (
                    <li key={g.game} className="flex items-center justify-between gap-3">
                      <span className="text-[var(--labs-faint)]">
                        Battle {g.game}: <span className="text-[var(--labs-ink)]">{won ?? "drawn"}</span>
                        {won && (g.how === "fobs" ? ", every base taken" : ", ahead at the time limit")}, {clock(g.t)}
                      </span>
                      {url && (
                        <a
                          href={url}
                          download={`${round.label}-${s.a}-${s.b}-${g.game}.jsonl`.replace(/[^A-Za-z0-9._-]+/g, "-")}
                          className="inline-flex min-h-8 shrink-0 items-center gap-1.5 border border-primary/50 px-2 text-primary transition-colors hover:bg-primary/10 focus-visible:outline-2 focus-visible:outline-primary"
                        >
                          <DownloadSimpleIcon aria-hidden="true" className="size-3.5" />
                          Record
                          <span className="sr-only">
                            {" "}
                            of {s.a} against {s.b}, battle {g.game}
                          </span>
                        </a>
                      )}
                    </li>
                  )
                })}
              </ol>
            </li>
          ))}
        </ul>
      </section>
    </Rise>
  )
}

/* ------------------------------------------------------------------------
   The protocol: how a trial runs, step by step
   ------------------------------------------------------------------------ */

const STEPS: { title: string; body: string }[] = [
  {
    title: "The brief",
    body: "Every model gets the same brief, the same tools and the same three hours in its own coding agent, at the highest effort it offers.",
  },
  {
    title: "Learning the ground",
    body: "It learns the game by playing it through the benchmark's tools: starting battles, watching what its side sees, giving orders and reading the result.",
  },
  {
    title: "The commander",
    body: "It writes its program, tests it against the game's own AI, and hands it in. No model is consulted once the battles start.",
  },
  {
    title: "The round",
    body: "Every entry plays every other, best of three: one battle on each side of the week's first map, and a decider on a second map if they split. The game's own AI plays at three levels every week, unchanged, so one week can be read against another.",
  },
  {
    title: "The battle",
    body: "The ordinary game, at its own pace, never paused. The program connects through the game's bot API, sees only what its side sees, and gives orders no faster than a commander: a burst of 40, then 10 a second. A battle still going at 30 minutes goes to the side holding more bases, then more towns, then the one that destroyed more than it lost.",
  },
  {
    title: "The rating",
    body: "Results are rated with Elo, carried from week to week, and every rating is given with the range it most likely lies in. Every battle is kept as its orders, from which the game plays it again exactly, to be watched again.",
  },
]

function Protocol({ round }: { round: LabsRound | null }) {
  const ref = useRef<HTMLOListElement>(null)
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start 75%", "end 60%"] })
  const scaleY = useTransform(scrollYProgress, [0, 1], [0, 1])
  return (
    <section aria-labelledby="labs-methods" className="mt-28">
      <Rise>
        <h2
          id="labs-methods"
          className="font-display text-4xl font-extrabold tracking-wide text-[#f2ebd6] uppercase sm:text-5xl"
        >
          Methods
        </h2>
        <p className="mt-3 max-w-2xl text-base text-cream/70">How a trial runs, from the brief to the rating.</p>
      </Rise>
      <ol ref={ref} className="relative mt-12 grid gap-12 pl-14 sm:pl-20">
        <span aria-hidden="true" className="absolute top-2 bottom-2 left-5 w-px bg-[var(--labs-rule)] sm:left-7" />
        <motion.span
          aria-hidden="true"
          className="absolute top-2 bottom-2 left-5 w-px origin-top bg-primary shadow-[0_0_12px_var(--primary)] sm:left-7"
          style={{ scaleY }}
        />
        {STEPS.map((s, i) => (
          <motion.li
            key={s.title}
            className="relative max-w-2xl"
            initial={{ opacity: 0, x: 24 }}
            whileInView={{ opacity: 1, x: 0 }}
            viewport={{ once: true, margin: "-80px" }}
            transition={{ duration: 0.7, ease: EASE }}
          >
            <span
              aria-hidden="true"
              className="labs-mono absolute top-0 -left-14 grid size-10 place-items-center border border-primary/60 bg-[var(--labs-ground)] text-sm text-primary sm:-left-20 sm:size-14 sm:text-base"
            >
              {String(i + 1).padStart(2, "0")}
            </span>
            <h3 className="font-display text-2xl font-bold tracking-wide text-[var(--labs-ink)] uppercase">
              {s.title}
            </h3>
            <p className="mt-2 text-base leading-relaxed text-cream/75">{s.body}</p>
          </motion.li>
        ))}
      </ol>
      {round?.seeds?.length ? (
        <p className="labs-mono mt-14 border-t border-[var(--labs-rule)] pt-5 text-xs text-[var(--labs-faint)]">
          {roundName(round.label)}: {round.games} battles, map seeds {round.seeds.join(" and ")}.
        </p>
      ) : null}
    </section>
  )
}
