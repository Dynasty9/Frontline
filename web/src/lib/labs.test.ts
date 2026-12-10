import { describe, expect, it } from "vitest"
import {
  headToHead,
  latestRound,
  pedigree,
  roundName,
  sortRounds,
  verdict,
  winRate,
  type LabsRound,
  type LabsRow,
} from "@/lib/labs"

const row = (name: string, elo: number, ci: [number, number] | null, extra: Partial<LabsRow> = {}): LabsRow => ({
  rank: 1,
  name,
  model: "",
  kind: "bot",
  sw: 0,
  sd: 0,
  sl: 0,
  gw: 0,
  gd: 0,
  gl: 0,
  points: 0,
  elo,
  elo_ci: ci,
  games: 0,
  ...extra,
})

const round = (label: string, date: string, pilot = false): LabsRound => ({
  label,
  date,
  pilot,
  games: 0,
  seeds: [],
  settings: {},
  rows: [],
  series: [],
})

describe("labs", () => {
  it("shows the latest ranked round, a pilot only when there's nothing else", () => {
    const rounds = sortRounds([
      round("2026-W51", "2026-12-21"),
      round("pilot", "2026-12-22", true),
      round("2026-W50", "2026-12-14"),
    ])
    expect(latestRound(rounds)?.label).toBe("2026-W51")
    expect(latestRound([round("pilot", "2026-12-09", true)])?.label).toBe("pilot")
    expect(latestRound([])).toBeNull()
  })

  it("puts a Wilson interval round a game score, draws counting half", () => {
    const [p, lo, hi] = winRate({ gw: 6, gd: 2, gl: 2 })
    expect(p).toBeCloseTo(0.7)
    expect(lo).toBeGreaterThan(0.39)
    expect(lo).toBeLessThan(0.7)
    expect(hi).toBeLessThan(0.92)
    expect(winRate({ gw: 0, gd: 0, gl: 0 })).toEqual([0, 0, 1])
  })

  it("calls a lead clear only when the ranges don't overlap", () => {
    expect(verdict([row("A", 1600, [1560, 1640]), row("B", 1500, [1460, 1540])])).toBe("clear")
    expect(verdict([row("A", 1600, [1520, 1680]), row("B", 1500, [1460, 1540])])).toBe("close")
    expect(verdict([row("A", 1500, null)])).toBe("alone")
  })

  it("reads a pairing from either side", () => {
    const series = [
      {
        a: "A",
        b: "B",
        winner: "a" as const,
        wins: { a: 2, b: 1 },
        games: [
          { game: 1, seed: 1, a_team: 0, winner: "a" as const, how: "fobs", t: 900 },
          { game: 2, seed: 1, a_team: 1, winner: "b" as const, how: "time", t: 1800 },
          { game: 3, seed: 2, a_team: 0, winner: "a" as const, how: "time", t: 1800 },
        ],
      },
    ]
    expect(headToHead(series, "A", "B")).toEqual([2, 0, 1])
    expect(headToHead(series, "B", "A")).toEqual([1, 0, 2])
    expect(headToHead(series, "A", "C")).toBeNull()
  })

  it("names entrants and rounds plainly", () => {
    expect(pedigree({ name: "x", model: "", kind: "house" })).toMatch(/own AI/)
    expect(pedigree({ name: "x", model: "Model 9, high", kind: "bot" })).toBe("Model 9, high")
    expect(roundName("2026-W05")).toBe("Week 5, 2026")
    expect(roundName("pilot-2026-12-09")).toBe("Pilot round")
    expect(roundName("trial-3")).toBe("trial-3")
  })
})
