// The Labs page's hero: the round drawn as a ring of entrants, every series a chord.

import { FlaskIcon } from "@phosphor-icons/react"
import { motion, useReducedMotion } from "motion/react"
import { type CSSProperties, Fragment, type ReactNode } from "react"
import { HudCorners } from "@/components/footage"
import { roundName, type LabsRound, type LabsSeries } from "@/lib/labs"
import { EASE } from "@/components/labs/format"
import { Count } from "@/components/labs/motion"

export function Hero({ round }: { round: LabsRound | null }) {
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
