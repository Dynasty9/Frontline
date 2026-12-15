// The Labs report's battles, series by series, each with its orders to play again.

import { DownloadSimpleIcon } from "@phosphor-icons/react"
import { ordersUrl, type LabsRound } from "@/lib/labs"
import { cn } from "@/lib/utils"
import { Rise } from "@/components/labs/motion"

/** "4:05", for a battle's length in seconds */
const clock = (s: number) => `${Math.floor(s / 60)}:${String(Math.round(s % 60)).padStart(2, "0")}`

/**
 * Every battle of the round, series by series, each with its record: the
 * battle's orders, from which the game plays it again exactly.
 */
export function Battles({ round }: { round: LabsRound }) {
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
