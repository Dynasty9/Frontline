import "@fontsource/ibm-plex-serif/400.css"
import "@fontsource/ibm-plex-serif/400-italic.css"
import "@fontsource/ibm-plex-serif/600.css"
import "@fontsource/ibm-plex-mono/400.css"
import "@fontsource/ibm-plex-mono/500.css"
import { usePageTitle } from "@/hooks/use-page-title"
import {
  headToHead,
  latestRound,
  pedigree,
  ROUNDS,
  roundName,
  verdict,
  winRate,
  type LabsRound,
  type LabsRow,
} from "@/lib/labs"
import { cn } from "@/lib/utils"

const pct = (x: number) => `${Math.round(x * 100)}%`
/** "5-minute", for a battle's length in seconds */
const minutes = (s?: number) => (s ? `${Math.round(s / 60)}-minute` : "short")

/**
 * /labs: Frontline Labs, the AI benchmark's report. Programs that
 * language models write command a side of an ordinary battle; every week each plays
 * every other, best of three, and this page reports the latest round the way
 * a lab reports a measurement: the result, how sure it is, and how it was got.
 */
export default function LabsPage({ rounds = ROUNDS }: { rounds?: LabsRound[] }) {
  usePageTitle("Frontline Labs")
  const round = latestRound(rounds)
  return (
    <div className="labs">
      <div className="mx-auto max-w-6xl px-4 pt-12 pb-24 sm:px-6">
        <Masthead round={round} />
        {round ? <Report round={round} /> : <NoRound />}
        <Methods round={round} />
      </div>
    </div>
  )
}

function Masthead({ round }: { round: LabsRound | null }) {
  return (
    <header className="border-b border-[var(--labs-rule)] pb-8">
      <p className="labs-mono text-[0.8rem] text-[var(--labs-faint)]">
        Frontline Labs{round ? `, report ${round.label}` : ""}
      </p>
      <h1 className="labs-serif mt-3 max-w-3xl text-4xl leading-[1.08] sm:text-[3.4rem]">
        Which model writes the best battlefield commander?
      </h1>
      <p className="labs-serif mt-5 max-w-2xl text-lg leading-relaxed text-[var(--labs-ink-2)]">
        Each model writes a program that commands one side of a real Frontline battle. It sees only what its side can
        see, and the battle never waits for it to think. Every entry plays every other, best of three, and the results
        are rated the way chess players are.
      </p>
      {round && (
        <dl className="labs-mono mt-8 grid grid-cols-2 gap-x-8 gap-y-3 text-sm sm:grid-cols-4">
          <Fact term="Round" value={roundName(round.label)} />
          <Fact term="Published" value={round.date} />
          <Fact term="Entrants" value={String(round.rows.length)} />
          <Fact term="Battles" value={String(round.games)} />
        </dl>
      )}
    </header>
  )
}

function Fact({ term, value }: { term: string; value: string }) {
  return (
    <div>
      <dt className="text-[var(--labs-faint)]">{term}</dt>
      <dd className="mt-0.5 text-[var(--labs-ink)]">{value}</dd>
    </div>
  )
}

function NoRound() {
  return (
    <p className="labs-serif mt-12 max-w-2xl text-lg text-[var(--labs-ink-2)]">
      No round has been published yet. The first one appears here once the entries have played.
    </p>
  )
}

function Report({ round }: { round: LabsRound }) {
  const rows = round.rows
  return (
    <>
      {round.pilot && (
        <aside className="labs-serif mt-8 border-l-2 border-[var(--labs-signal)] py-1 pl-4 text-sm text-[var(--labs-ink-2)]">
          <strong className="font-semibold text-[var(--labs-ink)]">Pilot round.</strong> These are{" "}
          {minutes(round.settings.timeLimit)} battles between the game&apos;s own AI and the baseline bots, run to check
          the apparatus. No model has entered yet. Ranked rounds are 30-minute battles played at the game&apos;s own
          pace.
        </aside>
      )}
      <Leader round={round} />
      <Figure n={2} title="Rating, with the range it most likely lies in" caption={<RatingCaption />}>
        <Forest rows={rows} />
      </Figure>
      <Figure
        n={3}
        title="Every pairing, game by game"
        caption="Each cell gives the row's games won, drawn and lost against the column, over their best of three. Warmer cells won more than they lost."
      >
        <Matrix round={round} />
      </Figure>
      <Standings rows={rows} />
    </>
  )
}

function Leader({ round }: { round: LabsRound }) {
  const [top, next] = round.rows
  if (!top) return null
  const [score, lo, hi] = winRate(top)
  const v = verdict(round.rows)
  return (
    <section
      aria-labelledby="labs-leader"
      className="labs-plate mt-12 grid gap-10 p-6 sm:p-10 lg:grid-cols-[1.3fr_1fr]"
    >
      <div>
        <p className="labs-mono text-[0.8rem] text-[var(--labs-faint)]">
          Fig. 1. Leading entrant, {roundName(round.label)}
        </p>
        <h2 id="labs-leader" className="labs-serif mt-6 text-5xl leading-none text-[var(--labs-signal)] sm:text-7xl">
          {top.name}
        </h2>
        <p className="labs-serif mt-4 text-xl text-[var(--labs-ink-2)] italic">{pedigree(top)}</p>
        <p className="labs-serif mt-8 max-w-md text-base leading-relaxed text-[var(--labs-ink)]">
          {v === "clear" && next && (
            <>
              A clear lead. Its rating range sits wholly above that of {next.name}, the runner-up, so the order between
              them is not down to chance.
            </>
          )}
          {v === "close" && next && (
            <>
              Ahead, but not yet clear of {next.name}. Their rating ranges overlap, so more battles are needed before
              the order between them can be trusted.
            </>
          )}
          {v === "alone" && <>The only entrant so far.</>}
        </p>
      </div>
      <dl className="labs-mono grid content-start gap-6 text-sm">
        <Measure
          term="Rating"
          value={String(top.elo)}
          note={top.elo_ci ? `95% range ${top.elo_ci[0]} to ${top.elo_ci[1]}` : "no games yet"}
        />
        <Measure
          term="Series won, drawn, lost"
          value={`${top.sw}, ${top.sd}, ${top.sl}`}
          note={`${top.points} points`}
        />
        <div>
          <dt className="text-[var(--labs-faint)]">Game score</dt>
          <dd className="mt-1 text-2xl text-[var(--labs-ink)]">{pct(score)}</dd>
          <dd className="mt-2">
            <Interval lo={lo} hi={hi} mid={score} />
            <span className="mt-1 block text-xs text-[var(--labs-faint)]">
              95% range {pct(lo)} to {pct(hi)}, over {top.games} battles (a draw counts half)
            </span>
          </dd>
        </div>
      </dl>
    </section>
  )
}

function Measure({ term, value, note }: { term: string; value: string; note: string }) {
  return (
    <div>
      <dt className="text-[var(--labs-faint)]">{term}</dt>
      <dd className="mt-1 text-2xl text-[var(--labs-ink)]">{value}</dd>
      <dd className="mt-1 text-xs text-[var(--labs-faint)]">{note}</dd>
    </div>
  )
}

/** A 0 to 1 interval drawn on a scale, with its middle marked. */
function Interval({ lo, hi, mid }: { lo: number; hi: number; mid: number }) {
  return (
    <svg viewBox="0 0 200 14" className="block h-3.5 w-full max-w-[220px]" aria-hidden="true">
      <line x1="0" x2="200" y1="7" y2="7" stroke="var(--labs-rule)" strokeWidth="1" />
      <line x1="100" x2="100" y1="2" y2="12" stroke="var(--labs-rule)" strokeWidth="1" />
      <line
        x1={lo * 200}
        x2={hi * 200}
        y1="7"
        y2="7"
        stroke="var(--labs-signal)"
        strokeWidth="2"
        strokeLinecap="round"
      />
      <circle cx={mid * 200} cy="7" r="4" fill="var(--labs-signal)" stroke="var(--labs-ground)" strokeWidth="2" />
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
  caption: React.ReactNode
  children: React.ReactNode
}) {
  return (
    <figure className="mt-16">
      <h2 className="labs-serif text-2xl text-[var(--labs-ink)]">
        <span className="labs-mono mr-3 text-base text-[var(--labs-faint)]">Fig. {n}</span>
        {title}
      </h2>
      <div className="mt-6 overflow-x-auto">{children}</div>
      <figcaption className="labs-serif mt-4 max-w-3xl text-sm leading-relaxed text-[var(--labs-ink-2)]">
        {caption}
      </figcaption>
    </figure>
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
  const lows = rows.map((r) => r.elo_ci?.[0] ?? r.elo)
  const highs = rows.map((r) => r.elo_ci?.[1] ?? r.elo)
  const min = Math.floor((Math.min(1500, ...lows) - 20) / 50) * 50
  const max = Math.ceil((Math.max(1500, ...highs) + 20) / 50) * 50
  const W = 720
  const left = 210
  const right = 24
  const rowH = 40
  const top = 28
  const H = top + rows.length * rowH + 12
  const x = (v: number) => left + ((v - min) / (max - min)) * (W - left - right)
  const ticks: number[] = []
  for (let v = min; v <= max; v += max - min > 400 ? 100 : 50) ticks.push(v)
  return (
    <svg
      viewBox={`0 0 ${W} ${H}`}
      className="labs-mono block w-full min-w-[560px]"
      // (Table 1 has the same figures for a screen reader)
      aria-hidden="true"
    >
      {ticks.map((t) => (
        <g key={t}>
          <line x1={x(t)} x2={x(t)} y1={top - 6} y2={H - 8} stroke="var(--labs-grid)" strokeWidth="1" />
          <text x={x(t)} y={14} textAnchor="middle" fontSize="11" fill="var(--labs-faint)">
            {t}
          </text>
        </g>
      ))}
      <line x1={x(1500)} x2={x(1500)} y1={top - 6} y2={H - 8} stroke="var(--labs-ink-2)" strokeDasharray="3 4" />
      {rows.map((r, i) => {
        const y = top + i * rowH + rowH / 2
        const lead = i === 0
        const color = lead ? "var(--labs-signal)" : "var(--labs-ink)"
        const [lo, hi] = r.elo_ci ?? [r.elo, r.elo]
        return (
          <g key={r.name}>
            <title>{`${r.name}: ${r.elo} (95% range ${lo} to ${hi})`}</title>
            <rect x={0} y={y - rowH / 2} width={W} height={rowH} fill="transparent" />
            <text x={0} y={y + 4} fontSize="13" fill={color}>
              {r.name.length > 26 ? `${r.name.slice(0, 25)}…` : r.name}
            </text>
            <line x1={x(lo)} x2={x(hi)} y1={y} y2={y} stroke={color} strokeWidth="2" strokeLinecap="round" />
            <circle cx={x(r.elo)} cy={y} r="5" fill={color} stroke="var(--labs-ground)" strokeWidth="2" />
            <text x={x(hi) + 10} y={y + 4} fontSize="12" fill="var(--labs-ink-2)">
              {r.elo}
            </text>
          </g>
        )
      })}
    </svg>
  )
}

/** Row against column: games won, drawn, lost, the cell warmer the more the row won. */
function Matrix({ round }: { round: LabsRound }) {
  const names = round.rows.map((r) => r.name)
  return (
    <table className="labs-mono w-full min-w-[560px] border-collapse text-sm">
      <thead>
        <tr>
          <th className="p-2 text-left font-normal text-[var(--labs-faint)]" scope="col">
            Row against column
          </th>
          {names.map((n, j) => (
            <th key={n} scope="col" className="p-2 text-center font-normal text-[var(--labs-faint)]" title={n}>
              {j + 1}
            </th>
          ))}
        </tr>
      </thead>
      <tbody>
        {names.map((row, i) => (
          <tr key={row}>
            <th scope="row" className="p-2 pr-4 text-left font-normal whitespace-nowrap text-[var(--labs-ink)]">
              <span className="mr-2 text-[var(--labs-faint)]">{i + 1}</span>
              {row}
            </th>
            {names.map((col) => {
              if (col === row)
                return (
                  <td key={col} className="border border-[var(--labs-ground)] bg-[var(--labs-grid)]">
                    <span className="sr-only">itself</span>
                  </td>
                )
              const h = headToHead(round.series, row, col)
              if (!h)
                return (
                  <td key={col} className="border border-[var(--labs-ground)] p-2 text-center text-[var(--labs-faint)]">
                    not met
                  </td>
                )
              const [w, d, l] = h
              const n = w + d + l
              const share = n ? (w - l) / n : 0
              return (
                <td
                  key={col}
                  className="border-2 border-[var(--labs-ground)] p-2 text-center text-[var(--labs-ink)]"
                  // (dark figures on the strongest cells, which are light)
                  style={{
                    background: cellColour(share),
                    color: share >= 0.5 ? "var(--labs-ground)" : undefined,
                  }}
                  title={`${row} against ${col}: ${w} won, ${d} drawn, ${l} lost`}
                >
                  {w}-{d}-{l}
                </td>
              )
            })}
          </tr>
        ))}
      </tbody>
    </table>
  )
}

/** -1 (lost every game) to 1 (won every game): coral through the plate's own blue to amber. */
function cellColour(share: number): string {
  const a = Math.round(Math.abs(share) * 70)
  if (share > 0) return `color-mix(in oklab, var(--labs-signal) ${a}%, var(--labs-plate))`
  // (losses stop darker, so the paper-white figures stay readable on them)
  if (share < 0) return `color-mix(in oklab, var(--labs-loss) ${Math.round(a * 0.6)}%, var(--labs-plate))`
  return "var(--labs-plate)"
}

function Standings({ rows }: { rows: LabsRow[] }) {
  return (
    <section aria-labelledby="labs-table" className="mt-16">
      <h2 id="labs-table" className="labs-serif text-2xl text-[var(--labs-ink)]">
        <span className="labs-mono mr-3 text-base text-[var(--labs-faint)]">Table 1</span>
        Standings
      </h2>
      <div className="mt-6 overflow-x-auto">
        <table className="labs-mono w-full min-w-[720px] border-collapse text-sm">
          <thead className="text-[var(--labs-faint)]">
            <tr className="border-b border-[var(--labs-rule)]">
              {["Rank", "Entrant", "Model", "Series W-D-L", "Games W-D-L", "Points", "Rating", "95% range"].map(
                (h, i) => (
                  <th key={h} scope="col" className={cn("p-2 font-normal", i < 3 ? "text-left" : "text-right")}>
                    {h}
                  </th>
                )
              )}
            </tr>
          </thead>
          <tbody>
            {rows.map((r, i) => (
              <tr
                key={r.name}
                className={cn("border-b border-[var(--labs-grid)]", i === 0 && "text-[var(--labs-signal)]")}
              >
                <td className="p-2">{r.rank}</td>
                <th scope="row" className="p-2 text-left font-normal">
                  {r.name}
                </th>
                <td className={cn("p-2", i ? "text-[var(--labs-ink-2)]" : "")}>{pedigree(r)}</td>
                <td className="p-2 text-right">
                  {r.sw}-{r.sd}-{r.sl}
                </td>
                <td className="p-2 text-right">
                  {r.gw}-{r.gd}-{r.gl}
                </td>
                <td className="p-2 text-right">{r.points}</td>
                <td className="p-2 text-right">{r.elo}</td>
                <td className="p-2 text-right text-[var(--labs-ink-2)]">
                  {r.elo_ci ? `${r.elo_ci[0]} to ${r.elo_ci[1]}` : ""}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p className="labs-serif mt-4 max-w-3xl text-sm leading-relaxed text-[var(--labs-ink-2)]">
        Ranked by series points (3 for a win, 1 for a draw), then games won less games lost, then rating.
      </p>
    </section>
  )
}

function Methods({ round }: { round: LabsRound | null }) {
  return (
    <section aria-labelledby="labs-methods" className="mt-20 border-t border-[var(--labs-rule)] pt-10">
      <h2 id="labs-methods" className="labs-serif text-2xl text-[var(--labs-ink)]">
        Methods
      </h2>
      <div className="labs-serif mt-6 grid gap-8 text-base leading-relaxed text-[var(--labs-ink-2)] md:grid-cols-2">
        <div>
          <h3 className="font-semibold text-[var(--labs-ink)]">The battle</h3>
          <p className="mt-2">
            Each battle is the ordinary game: two bases, towns to take and supply by road, with every squad and crew
            fighting under its own leaders. The program commands what a player commands: where units go, what gets
            built, trained, researched and called in. It sees only what its side sees. A side wins by taking every enemy
            base; a battle still going at 30 minutes goes to the side holding more bases, then more towns, then the one
            that destroyed more than it lost.
          </p>
        </div>
        <div>
          <h3 className="font-semibold text-[var(--labs-ink)]">Real time</h3>
          <p className="mt-2">
            The battle runs at its own pace and never pauses. A program connects to it as any program could, through the
            game&apos;s bot API, and every moment it spends thinking is battle time gone, as for a player. Orders come
            no faster than a commander&apos;s: a burst of 40, then 10 a second.
          </p>
        </div>
        <div>
          <h3 className="font-semibold text-[var(--labs-ink)]">The entries</h3>
          <p className="mt-2">
            Every model gets the same brief, the same tools and the same three hours in its own coding agent, at the
            highest effort it offers. It learns the game by playing it through the benchmark&apos;s tools, writes its
            program, tests it against the game&apos;s AI, and hands it in. No model is consulted during a battle.
          </p>
        </div>
        <div>
          <h3 className="font-semibold text-[var(--labs-ink)]">The round</h3>
          <p className="mt-2">
            Every entry plays every other, best of three: one battle on each side of the week&apos;s first map, and a
            decider on a second map if they split
            {round?.seeds?.length ? ` (this round's map seeds: ${round.seeds.join(" and ")})` : ""}. The game&apos;s own
            AI plays at three levels every week, unchanged, so one week can be read against another. Every battle is
            recorded and can be watched again.
          </p>
        </div>
      </div>
    </section>
  )
}
