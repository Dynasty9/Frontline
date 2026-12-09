import { accountGet } from "@/lib/account"
import { MATCHMAKER_URL } from "@/lib/config"

// The crash and performance reports players' games send (matchmaker/src/telemetry.js),
// for the developers' /reports page. Reading them takes a signed-in account the
// database lists as a developer (its admins table), or the matchmaker's
// ERRORS_TOKEN, which the page keeps in this browser once it's typed in.

export type Summary = Partial<
  Record<
    | "seconds"
    | "frames"
    | "fps"
    | "ms_p50"
    | "ms_p95"
    | "ms_p99"
    | "ms_max"
    | "low1"
    | "sim_ms"
    | "view_ms"
    | "rcpu_ms"
    | "gpu_ms"
    | "hitches"
    | "hitches_100"
    | "hitches_250"
    | "mem_mb"
    | "units",
    number
  >
>

export type ReportHead = {
  id: string
  received_at: string
  kind: "crash" | "perf"
  version: string
  os: string
  gpu: string
  driver: string
  session: string
  title: string
  bad: boolean
  summary: Summary | null
  where: string
}

export type Hitch = {
  t: number
  ms: number
  median?: number
  sim?: number
  view?: number
  rcpu?: number
  gpu?: number
  compiles?: number
  errors?: number
  cause: string
}

export type Perf = {
  summary: Summary
  settings: Record<string, string | number>
  columns: string[]
  rows: number[][]
  hitches: Hitch[]
  errors: { text: string; where: string; count: number }[]
}

export type Report = Omit<ReportHead, "summary" | "where"> & {
  body: {
    // a crash
    message?: string
    where?: string
    context?: string
    backtrace?: string[]
    log?: string[]
    perf?: Perf | null
  } & Partial<Perf>
}

const TOKEN_KEY = "frontline.reports-token"

export const savedToken = () => {
  try {
    return localStorage.getItem(TOKEN_KEY) ?? ""
  } catch {
    return ""
  }
}

export const saveToken = (t: string) => {
  try {
    if (t) localStorage.setItem(TOKEN_KEY, t)
    else localStorage.removeItem(TOKEN_KEY)
  } catch {
    // (private browsing: it lasts the visit)
  }
}

export class ReportsError extends Error {
  status: number
  constructor(message: string, status: number) {
    super(message)
    this.status = status
  }
}

/** How the page reads: with the reports token, or (null) as the signed-in account. */
export type Reader = string | null

const why = (status: number) =>
  status === 401
    ? "Sign in with a developer account, or give the reports token."
    : status === 403
      ? "That account is not a developer."
      : status === 404
        ? "Reports are not set up on this matchmaker."
        : `The matchmaker answered ${status}.`

async function get<T>(path: string, reader: Reader, signal?: AbortSignal): Promise<T> {
  if (reader === null) {
    try {
      return await accountGet<T>(path)
    } catch (e) {
      const status = (e as { status?: number }).status ?? 0
      throw new ReportsError(status ? why(status) : (e as Error).message, status)
    }
  }
  const res = await fetch(MATCHMAKER_URL + path, {
    signal,
    headers: { Accept: "application/json", Authorization: `Bearer ${reader}` },
  })
  if (!res.ok) throw new ReportsError(why(res.status), res.status)
  return (await res.json()) as T
}

export const fetchReports = (token: Reader, kind: "" | "crash" | "perf", before = "", signal?: AbortSignal) =>
  get<{ store: string; reports: ReportHead[] }>(
    `/reports?limit=50${kind ? `&kind=${kind}` : ""}${before ? `&before=${encodeURIComponent(before)}` : ""}`,
    token,
    signal
  )

export const fetchReport = (token: Reader, id: string, signal?: AbortSignal) =>
  get<{ report: Report }>(`/reports/${encodeURIComponent(id)}`, token, signal).then((r) => r.report)

/** The perf trail a report carries: a crash's minutes before it, or a battle's last minutes. */
export const perfOf = (r: Report): Perf | null => {
  if (r.kind === "crash") return r.body.perf ?? null
  return r.body.summary ? (r.body as Perf) : null
}

/** One column of a trail ("ms", "sim"...) as numbers, by the battle time ("t") of each row. */
export function series(perf: Perf, column: string): { t: number; v: number }[] {
  const ti = perf.columns.indexOf("t")
  const vi = perf.columns.indexOf(column)
  if (ti < 0 || vi < 0) return []
  return perf.rows.map((row) => ({ t: row[ti] ?? 0, v: row[vi] ?? 0 }))
}

/** "3 min 20 s", "45 s" */
export function duration(s: number | undefined): string {
  if (!s) return "-"
  const m = Math.floor(s / 60)
  return m ? `${m} min ${Math.round(s % 60)} s` : `${Math.round(s)} s`
}
