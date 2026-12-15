// The Labs report's lead: the leading entrant, the verdict and the measures behind it.

import { motion } from "motion/react"
import { type ReactNode } from "react"
import { HudCorners } from "@/components/footage"
import { pedigree, roundName, verdict, winRate, type LabsRound, type LabsRow } from "@/lib/labs"
import { EASE, pct } from "@/components/labs/format"
import { Count, Rise } from "@/components/labs/motion"

export function Leader({ round }: { round: LabsRound }) {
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
