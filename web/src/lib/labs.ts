// Frontline Labs: the AI benchmark's published rounds (docs/AI_BENCHMARK.md).
// Each round's leaderboard is filed in tools/arena/results/<label>.json by the
// runner (`node tools/arena/run.mjs publish`), and built into the site from
// there, as the Field Manual's tables are read from the game's own files.

export type LabsRow = {
  rank: number
  name: string
  /** the model (and effort) that wrote the bot; "" for the built-in AI and the baseline bots */
  model: string
  kind: "house" | "bot"
  /** series won, drawn, lost */
  sw: number
  sd: number
  sl: number
  /** games won, drawn, lost */
  gw: number
  gd: number
  gl: number
  points: number
  elo: number
  /** the middle 95% of the rating over resampled games (a bootstrap); null before any game */
  elo_ci: [number, number] | null
  games: number
}

export type LabsGame = {
  game: number
  seed: number
  a_team: number
  winner: "a" | "b" | null
  how: string
  t: number
  /** the battle's orders, from which it plays again (results/<label>/<series>/g<N>.jsonl) */
  orders?: string
}

export type LabsSeries = {
  a: string
  b: string
  winner: "a" | "b" | null
  wins: { a: number; b: number }
  games: LabsGame[]
}

export type LabsRound = {
  label: string
  date: string
  /** a trial of the apparatus: short battles, no models yet */
  pilot: boolean
  games: number
  seeds: number[]
  settings: { timeLimit?: number; mapSize?: number; speed?: number }
  rows: LabsRow[]
  series: LabsSeries[]
}

const files = import.meta.glob<LabsRound>("../../../tools/arena/results/*.json", { eager: true, import: "default" })

// (each battle's orders file, built into the site as a download: its path under results/ to its URL)
const orderFiles = import.meta.glob<string>("../../../tools/arena/results/**/*.jsonl", {
  eager: true,
  query: "?url",
  import: "default",
})

/** Where to download a battle's orders (LabsGame.orders), or null if the site doesn't have them. */
export function ordersUrl(rel?: string): string | null {
  return rel ? (orderFiles[`../../../tools/arena/results/${rel}`] ?? null) : null
}

/** Every published round, oldest first. */
export const ROUNDS: LabsRound[] = sortRounds(Object.values(files))

export function sortRounds(rounds: LabsRound[]): LabsRound[] {
  return rounds.toSorted((x, y) => (x.date === y.date ? (x.label < y.label ? -1 : 1) : x.date < y.date ? -1 : 1))
}

/** The round to show: the latest ranked one, else the latest pilot. */
export function latestRound(rounds: LabsRound[] = ROUNDS): LabsRound | null {
  const ranked = rounds.filter((r) => !r.pilot)
  return (ranked.length ? ranked : rounds).at(-1) ?? null
}

/**
 * A game score (wins, with draws counted half) and the 95% Wilson interval
 * around it: the range the entrant's true rate most likely lies in, given how
 * few games it has played. [score, low, high], each 0 to 1.
 */
export function winRate(r: Pick<LabsRow, "gw" | "gd" | "gl">): [number, number, number] {
  const n = r.gw + r.gd + r.gl
  if (!n) return [0, 0, 1]
  const p = (r.gw + r.gd / 2) / n
  const z = 1.96
  const d = 1 + (z * z) / n
  const mid = (p + (z * z) / (2 * n)) / d
  const half = (z * Math.sqrt((p * (1 - p)) / n + (z * z) / (4 * n * n))) / d
  return [p, Math.max(0, mid - half), Math.min(1, mid + half)]
}

export type Verdict = "clear" | "close" | "alone"

/**
 * Whether the leader's lead is more than chance: clear when its rating's
 * interval lies wholly above the runner-up's, close when the two overlap.
 */
export function verdict(rows: LabsRow[]): Verdict {
  const [a, b] = rows
  if (!a || !b) return "alone"
  if (a.elo_ci && b.elo_ci && a.elo_ci[0] > b.elo_ci[1]) return "clear"
  return "close"
}

/** Who an entrant is, in words: its model, or what kind of opponent it is. */
export function pedigree(r: Pick<LabsRow, "model" | "kind" | "name">): string {
  if (r.model) return r.model
  if (r.kind === "house") return "The game's own AI commander"
  return "Baseline bot"
}

/** One pairing's games, from `row`'s side: [won, drawn, lost], or null if they didn't meet. */
export function headToHead(series: LabsSeries[], row: string, col: string): [number, number, number] | null {
  const s = series.find((x) => (x.a === row && x.b === col) || (x.a === col && x.b === row))
  if (!s) return null
  const me = s.a === row ? "a" : "b"
  let w = 0
  let d = 0
  let l = 0
  for (const g of s.games) {
    if (g.winner === null) d++
    else if (g.winner === me) w++
    else l++
  }
  return [w, d, l]
}

/** A round's label as a reader would say it: "Week 50, 2026", or the label itself. */
export function roundName(label: string): string {
  const m = /^(\d{4})-W(\d{2})$/.exec(label)
  if (m) return `Week ${Number(m[2])}, ${m[1]}`
  return label.startsWith("pilot") ? "Pilot round" : label
}
