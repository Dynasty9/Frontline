// The Labs report's figures: ratings with their ranges, and every pairing game by game.

import { motion, type Variants } from "motion/react"
import { type ReactNode, useState } from "react"
import { headToHead, type LabsRound, type LabsRow } from "@/lib/labs"
import { cn } from "@/lib/utils"
import { EASE } from "@/components/labs/format"
import { Rise } from "@/components/labs/motion"

export function Figure({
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

export function RatingCaption() {
  return (
    <>
      Each dot is an entrant&apos;s rating after the round (Elo, every entrant starting at 1500 and carrying its rating
      from week to week). The line through it is the middle 95% of the ratings it got when the round&apos;s battles were
      drawn again at random, 400 times. Where two lines overlap, the round can&apos;t yet tell those two apart.
    </>
  )
}

/** Ratings as dots with their 95% ranges, one row an entrant (a forest plot). */
export function Forest({ rows }: { rows: LabsRow[] }) {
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
export function Matrix({ round }: { round: LabsRound }) {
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
