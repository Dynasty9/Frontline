// The Labs report's standings table.

import { motion, type Variants } from "motion/react"
import { pedigree, type LabsRow } from "@/lib/labs"
import { cn } from "@/lib/utils"
import { EASE } from "@/components/labs/format"
import { Rise } from "@/components/labs/motion"

const standing: Variants = {
  hidden: { opacity: 0, x: -24 },
  shown: (i: number) => ({ opacity: 1, x: 0, transition: { duration: 0.6, ease: EASE, delay: 0.1 + i * 0.08 } }),
}

export function Standings({ rows }: { rows: LabsRow[] }) {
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
