import { useEffect, useLayoutEffect, useMemo, useRef, useState } from "react"
import { Link, useSearchParams } from "react-router"
import { SectionLabel } from "@/components/battles"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { usePageTitle } from "@/hooks/use-page-title"
import { openSignIn } from "@/hooks/use-sign-in-dialog"
import { useAccount } from "@/lib/account"
import {
  duration,
  fetchReport,
  fetchReports,
  type Perf,
  perfOf,
  type Reader,
  type Report,
  type ReportHead,
  savedToken,
  saveToken,
  series,
} from "@/lib/reports"

type Kind = "" | "crash" | "perf"
const KINDS: [Kind, string][] = [
  ["", "All"],
  ["crash", "Crashes"],
  ["perf", "Performance"],
]

const when = (iso: string) =>
  new Date(iso).toLocaleString(undefined, { month: "short", day: "numeric", hour: "2-digit", minute: "2-digit" })
const ms = (v: number | undefined) => (v === undefined ? "-" : `${Math.round(v)} ms`)

/**
 * /reports: the crash and performance reports players' games send. For the
 * developers: a signed-in account the database lists as one, or whoever holds
 * the matchmaker's ERRORS_TOKEN.
 */
export default function ReportsPage() {
  usePageTitle("Reports")
  const { user } = useAccount()
  const [token, setToken] = useState(savedToken)
  const [search, setSearch] = useSearchParams()
  const id = search.get("id")
  // the account if signed in, unless a token was given
  const reader: Reader | undefined = token ? token : user ? null : undefined

  if (reader === undefined) return <TokenForm onToken={(t) => (saveToken(t), setToken(t))} />
  return (
    <div className="mx-auto max-w-6xl px-4 pt-14 pb-24 sm:px-6">
      <div className="flex items-baseline justify-between gap-4">
        <SectionLabel>Developers / Reports</SectionLabel>
        {token && (
          <button
            className="font-mono text-xs text-muted-foreground uppercase hover:text-foreground"
            onClick={() => (saveToken(""), setToken(""))}
          >
            Forget token
          </button>
        )}
      </div>
      {id ? (
        <ReportView reader={reader} id={id} onBack={() => setSearch({})} />
      ) : (
        <ReportList reader={reader} onOpen={(rid) => setSearch({ id: rid })} />
      )}
    </div>
  )
}

function TokenForm({ onToken }: { onToken: (t: string) => void }) {
  const [value, setValue] = useState("")
  return (
    <div className="mx-auto max-w-md px-4 pt-24 pb-32">
      <SectionLabel>Developers / Reports</SectionLabel>
      <h1 className="mt-3 font-display text-4xl font-extrabold uppercase">Crash and performance reports</h1>
      <p className="mt-4 text-sm text-muted-foreground">
        These are for the developers. Sign in with a developer account, or paste the matchmaker&apos;s{" "}
        <code>ERRORS_TOKEN</code> (it stays in this browser).
      </p>
      <form
        className="mt-6 flex gap-2"
        onSubmit={(e) => {
          e.preventDefault()
          if (value.trim()) onToken(value.trim())
        }}
      >
        <Input type="password" value={value} onChange={(e) => setValue(e.target.value)} placeholder="Token" />
        <Button type="submit">Open</Button>
      </form>
      <Button variant="outline" className="mt-4" onClick={openSignIn}>
        Sign in
      </Button>
    </div>
  )
}

/** What `load` gives, loaded again whenever `key` changes. */
function useLoad<T>(load: (signal: AbortSignal) => Promise<T>, key: string) {
  const [state, setState] = useState<{ key: string; data?: T; error?: string }>({ key: "" })
  const loader = useRef(load)
  useLayoutEffect(() => {
    loader.current = load
  })
  useEffect(() => {
    const ctl = new AbortController()
    loader.current(ctl.signal).then(
      (data) => setState({ key, data }),
      (e: Error) => {
        if (!ctl.signal.aborted) setState({ key, error: e.message })
      }
    )
    return () => ctl.abort()
  }, [key])
  return { ...state, loading: state.key !== key }
}

function ReportList({ reader, onOpen }: { reader: Reader; onOpen: (id: string) => void }) {
  const [kind, setKind] = useState<Kind>("")
  const [badOnly, setBadOnly] = useState(false)
  const list = useLoad((s) => fetchReports(reader, kind, "", s), `${reader ?? "account"}|${kind}`)
  const rows = (list.data?.reports ?? []).filter((r) => !badOnly || r.bad)
  return (
    <>
      <h1 className="mt-3 font-display text-5xl leading-none font-extrabold uppercase">Reports</h1>
      <div className="mt-8 flex flex-wrap items-center gap-2">
        {KINDS.map(([k, label]) => (
          <Button key={k} size="sm" variant={k === kind ? "default" : "outline"} onClick={() => setKind(k)}>
            {label}
          </Button>
        ))}
        <label className="ml-3 flex items-center gap-2 text-sm text-muted-foreground">
          <input type="checkbox" checked={badOnly} onChange={(e) => setBadOnly(e.target.checked)} />
          Only bad runs
        </label>
        {list.data && (
          <span className="ml-auto font-mono text-xs text-muted-foreground uppercase">
            Stored in {list.data.store === "supabase" ? "the database" : "memory (until the next deploy)"}
          </span>
        )}
      </div>
      {list.error && <p className="mt-6 text-destructive">{list.error}</p>}
      {!list.error && !list.loading && rows.length === 0 && (
        <p className="mt-6 text-muted-foreground">No reports yet.</p>
      )}
      <div className="mt-6 overflow-x-auto">
        <table className="w-full text-left text-sm">
          <thead className="font-mono text-xs text-muted-foreground uppercase">
            <tr className="border-b">
              <th className="py-2 pr-3 font-normal">When</th>
              <th className="py-2 pr-3 font-normal">What</th>
              <th className="py-2 pr-3 font-normal">Version</th>
              <th className="py-2 pr-3 font-normal">Machine</th>
              <th className="py-2 pr-3 text-right font-normal">FPS</th>
              <th className="py-2 pr-3 text-right font-normal">p95</th>
              <th className="py-2 text-right font-normal">Stutters ≥250 ms</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => (
              <ReportRow key={r.id} r={r} onOpen={onOpen} />
            ))}
          </tbody>
        </table>
      </div>
    </>
  )
}

function ReportRow({ r, onOpen }: { r: ReportHead; onOpen: (id: string) => void }) {
  const s = r.summary ?? {}
  return (
    <tr className="cursor-pointer border-b hover:bg-muted/40" onClick={() => onOpen(r.id)}>
      <td className="py-2 pr-3 font-mono text-xs whitespace-nowrap">{when(r.received_at)}</td>
      <td className="py-2 pr-3">
        <div className="flex items-center gap-2">
          <Badge variant={r.kind === "crash" ? "destructive" : r.bad ? "secondary" : "outline"}>
            {r.kind === "crash" ? "Crash" : r.bad ? "Slow" : "Battle"}
          </Badge>
          <Link
            to={`?id=${r.id}`}
            onClick={(e) => e.stopPropagation()}
            className="line-clamp-1 hover:text-primary"
            title={r.where || r.title}
          >
            {r.kind === "crash" ? r.title : `${duration(s.seconds)} battle`}
          </Link>
        </div>
        {r.where && <div className="mt-0.5 line-clamp-1 font-mono text-xs text-muted-foreground">{r.where}</div>}
      </td>
      <td className="py-2 pr-3 font-mono text-xs">{r.version || "-"}</td>
      <td className="max-w-56 py-2 pr-3 text-xs text-muted-foreground">
        <div className="line-clamp-1">{r.gpu || "-"}</div>
        <div className="line-clamp-1">{r.os}</div>
      </td>
      <td className="py-2 pr-3 text-right font-mono text-xs">{s.fps ?? "-"}</td>
      <td className="py-2 pr-3 text-right font-mono text-xs">{ms(s.ms_p95)}</td>
      <td className="py-2 text-right font-mono text-xs">{s.hitches_250 ?? "-"}</td>
    </tr>
  )
}

function ReportView({ reader, id, onBack }: { reader: Reader; id: string; onBack: () => void }) {
  const r = useLoad((s) => fetchReport(reader, id, s), `${reader ?? "account"}|${id}`)
  return (
    <div>
      <button className="mt-4 font-mono text-xs text-muted-foreground uppercase hover:text-foreground" onClick={onBack}>
        ← All reports
      </button>
      {r.error && <p className="mt-6 text-destructive">{r.error}</p>}
      {r.data && <ReportBody report={r.data} />}
    </div>
  )
}

function ReportBody({ report: r }: { report: Report }) {
  const perf = perfOf(r)
  return (
    <>
      <h1 className="mt-3 font-display text-3xl leading-tight font-extrabold uppercase sm:text-4xl">
        {r.kind === "crash" ? r.title : `Battle performance${r.title === "quit" ? " (closed mid-battle)" : ""}`}
      </h1>
      <p className="mt-2 font-mono text-xs text-muted-foreground">
        {when(r.received_at)} · v{r.version || "?"} · {r.os} · {r.gpu} · {r.driver}
        {r.body.context ? ` · in the ${r.body.context}` : ""} · session {r.session}
      </p>
      {r.kind === "crash" && <CrashDetail report={r} />}
      {perf ? (
        <PerfDetail perf={perf} crash={r.kind === "crash"} />
      ) : (
        <p className="mt-8 text-muted-foreground">
          No frame times came with this one (it crashed in the menus, or before a battle had run a few seconds).
        </p>
      )}
    </>
  )
}

function Block({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section className="mt-10">
      <h2 className="font-display text-xl font-bold uppercase">{title}</h2>
      <div className="mt-3">{children}</div>
    </section>
  )
}

function CrashDetail({ report: r }: { report: Report }) {
  const b = r.body
  return (
    <>
      {b.where && (
        <Block title="Where">
          <p className="font-mono text-sm">{b.where}</p>
        </Block>
      )}
      {!!b.backtrace?.length && (
        <Block title="Script calls (most recent first)">
          <pre className="overflow-x-auto bg-muted/40 p-3 font-mono text-xs leading-relaxed">
            {b.backtrace.join("\n")}
          </pre>
        </Block>
      )}
      {!!b.log?.length && (
        <Block title="Last log lines">
          <pre className="max-h-96 overflow-auto bg-muted/40 p-3 font-mono text-xs leading-relaxed">
            {b.log.join("\n")}
          </pre>
        </Block>
      )}
    </>
  )
}

const STATS: [keyof Perf["summary"], string, (v: number) => string][] = [
  ["seconds", "Measured", (v) => duration(v)],
  ["fps", "Average FPS", (v) => String(v)],
  ["ms_p50", "Frame, median", (v) => ms(v)],
  ["ms_p95", "Frame, 95th %", (v) => ms(v)],
  ["ms_p99", "Frame, 99th %", (v) => ms(v)],
  ["ms_max", "Worst frame", (v) => ms(v)],
  ["sim_ms", "Game logic", (v) => `${v.toFixed(1)} ms`],
  ["view_ms", "View scripts", (v) => `${v.toFixed(1)} ms`],
  ["rcpu_ms", "Renderer CPU", (v) => `${v.toFixed(1)} ms`],
  ["gpu_ms", "GPU", (v) => `${v.toFixed(1)} ms`],
  ["hitches_100", "Frames ≥100 ms", (v) => String(v)],
  ["hitches_250", "Frames ≥250 ms", (v) => String(v)],
  ["units", "Soldiers", (v) => String(v)],
  ["mem_mb", "Memory", (v) => `${v} MB`],
]

function PerfDetail({ perf, crash }: { perf: Perf; crash: boolean }) {
  const s = perf.summary
  return (
    <>
      <Block title={crash ? "The battle before the crash" : "Summary"}>
        <dl className="grid grid-cols-2 gap-x-6 gap-y-4 sm:grid-cols-4 lg:grid-cols-7">
          {STATS.filter(([k]) => s[k] !== undefined).map(([k, label, fmt]) => (
            <div key={k}>
              <dt className="font-mono text-[11px] text-muted-foreground uppercase">{label}</dt>
              <dd className="mt-1 font-mono text-lg">{fmt(s[k]!)}</dd>
            </div>
          ))}
        </dl>
      </Block>
      <Block title={crash ? "Frame time, last minutes before the crash" : "Frame time, last minutes"}>
        <FrameChart perf={perf} />
      </Block>
      {perf.hitches.length > 0 && (
        <Block title="Stutters">
          <table className="w-full text-left text-sm">
            <thead className="font-mono text-xs text-muted-foreground uppercase">
              <tr className="border-b">
                <th className="py-2 pr-3 font-normal">Battle time</th>
                <th className="py-2 pr-3 text-right font-normal">Frame</th>
                <th className="py-2 pr-3 text-right font-normal">Usual</th>
                <th className="py-2 font-normal">Likely cause</th>
              </tr>
            </thead>
            <tbody>
              {perf.hitches.map((h, i) => (
                <tr key={i} className="border-b">
                  <td className="py-2 pr-3 font-mono text-xs">{duration(h.t)}</td>
                  <td className="py-2 pr-3 text-right font-mono text-xs">{ms(h.ms)}</td>
                  <td className="py-2 pr-3 text-right font-mono text-xs">{ms(h.median)}</td>
                  <td className="py-2 text-xs">{h.cause}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </Block>
      )}
      {perf.errors.length > 0 && (
        <Block title="Engine errors logged">
          <ul className="space-y-1 font-mono text-xs">
            {perf.errors.map((e, i) => (
              <li key={i}>
                ×{e.count} {e.text} <span className="text-muted-foreground">at {e.where}</span>
              </li>
            ))}
          </ul>
        </Block>
      )}
      <Block title="Settings">
        <dl className="grid grid-cols-2 gap-x-6 gap-y-2 text-sm sm:grid-cols-3">
          {Object.entries(perf.settings).map(([k, v]) => (
            <div key={k} className="flex gap-2">
              <dt className="font-mono text-xs text-muted-foreground uppercase">{k.replace(/_/g, " ")}</dt>
              <dd className="font-mono text-xs">{String(v)}</dd>
            </div>
          ))}
        </dl>
      </Block>
    </>
  )
}

const W = 900
const H = 220
const PAD = { l: 44, r: 12, t: 10, b: 24 }

/** The average frame each second (a line) with its worst frame behind it (a band), and a crosshair to read any second. */
function FrameChart({ perf }: { perf: Perf }) {
  const avg = useMemo(() => series(perf, "ms"), [perf])
  const worst = useMemo(() => series(perf, "worst"), [perf])
  const [hover, setHover] = useState<number | null>(null)
  if (avg.length < 2) return <p className="text-sm text-muted-foreground">Too few seconds measured to draw.</p>
  const t0 = avg[0].t
  const t1 = avg[avg.length - 1].t
  const top = Math.max(50, ...worst.map((p) => p.v), ...avg.map((p) => p.v)) * 1.05
  const x = (t: number) => PAD.l + ((t - t0) / Math.max(0.001, t1 - t0)) * (W - PAD.l - PAD.r)
  const y = (v: number) => PAD.t + (1 - Math.min(v, top) / top) * (H - PAD.t - PAD.b)
  const line = avg.map((p, i) => `${i ? "L" : "M"}${x(p.t).toFixed(1)},${y(p.v).toFixed(1)}`).join("")
  const band =
    worst.length === avg.length
      ? `${worst.map((p, i) => `${i ? "L" : "M"}${x(p.t).toFixed(1)},${y(p.v).toFixed(1)}`).join("")}` +
        avg
          .toReversed()
          .map((p) => `L${x(p.t).toFixed(1)},${y(p.v).toFixed(1)}`)
          .join("") +
        "Z"
      : ""
  // the 60 and 30 FPS lines and round stutter sizes, leaving out any too close to the one below to read
  const ticks: number[] = []
  for (const v of [16.7, 33.3, 100, 250, 500, 1000, 2000])
    if (v < top && (ticks.length === 0 || y(ticks[ticks.length - 1]) - y(v) >= 14)) ticks.push(v)
  const cols = perf.columns
  const h = hover !== null ? perf.rows[hover] : null
  return (
    <div className="relative">
      <svg
        viewBox={`0 0 ${W} ${H}`}
        className="w-full"
        aria-label="Frame time each second"
        onMouseLeave={() => setHover(null)}
        onMouseMove={(e) => {
          const box = e.currentTarget.getBoundingClientRect()
          const px = ((e.clientX - box.left) / box.width) * W
          const t = t0 + ((px - PAD.l) / (W - PAD.l - PAD.r)) * (t1 - t0)
          let best = 0
          for (let i = 1; i < avg.length; i++) if (Math.abs(avg[i].t - t) < Math.abs(avg[best].t - t)) best = i
          setHover(best)
        }}
      >
        {ticks.map((v) => (
          <g key={v}>
            <line x1={PAD.l} x2={W - PAD.r} y1={y(v)} y2={y(v)} className="stroke-border" strokeWidth={1} />
            <text x={PAD.l - 6} y={y(v) + 4} textAnchor="end" className="fill-muted-foreground font-mono text-[10px]">
              {Math.round(v)}
            </text>
          </g>
        ))}
        <text x={PAD.l} y={H - 6} className="fill-muted-foreground font-mono text-[10px]">
          {duration(t0)}
        </text>
        <text x={W - PAD.r} y={H - 6} textAnchor="end" className="fill-muted-foreground font-mono text-[10px]">
          {duration(t1)}
        </text>
        {band && <path d={band} className="fill-primary/20" />}
        <path d={line} fill="none" className="stroke-primary" strokeWidth={2} strokeLinejoin="round" />
        {hover !== null && (
          <>
            <line
              x1={x(avg[hover].t)}
              x2={x(avg[hover].t)}
              y1={PAD.t}
              y2={H - PAD.b}
              className="stroke-foreground/40"
            />
            <circle
              cx={x(avg[hover].t)}
              cy={y(avg[hover].v)}
              r={4}
              className="fill-primary stroke-background"
              strokeWidth={2}
            />
          </>
        )}
      </svg>
      <p className="mt-1 font-mono text-[11px] text-muted-foreground">
        ms per frame: the line is each second&apos;s average, the band up to its worst frame
      </p>
      {h && (
        <div className="pointer-events-none absolute top-2 right-2 bg-background/95 p-2 font-mono text-[11px] shadow">
          {cols.map((c, i) => (
            <div key={c} className="flex justify-between gap-4">
              <span className="text-muted-foreground uppercase">{c}</span>
              <span>{h[i]}</span>
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
