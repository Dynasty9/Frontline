import { describe, expect, it } from "vitest"
import { duration, perfOf, type Report, series } from "./reports"

const perf = {
  summary: { seconds: 200, fps: 48 },
  settings: { quality: "high" },
  columns: ["t", "ms", "worst"],
  rows: [
    [10, 20, 31],
    [11, 22, 140],
  ],
  hitches: [],
  errors: [],
}
const base = { id: "x", received_at: "", version: "", os: "", gpu: "", driver: "", session: "", title: "", bad: false }

describe("reports", () => {
  it("reads a column of the trail by battle time", () => {
    expect(series(perf, "worst")).toEqual([
      { t: 10, v: 31 },
      { t: 11, v: 140 },
    ])
    expect(series(perf, "gpu")).toEqual([])
  })
  it("finds the trail in a crash and in a battle report", () => {
    expect(perfOf({ ...base, kind: "crash", body: { message: "x", perf } } as Report)).toBe(perf)
    expect(perfOf({ ...base, kind: "crash", body: { message: "x" } } as Report)).toBeNull()
    expect(perfOf({ ...base, kind: "perf", body: perf } as Report)?.summary.fps).toBe(48)
  })
  it("says how long", () => {
    expect(duration(200)).toBe("3 min 20 s")
    expect(duration(45)).toBe("45 s")
    expect(duration(0)).toBe("-")
  })
})
