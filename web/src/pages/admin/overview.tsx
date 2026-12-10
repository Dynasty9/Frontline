import { useQuery } from "@tanstack/react-query"
import { Link } from "react-router"
import { AdminHeading, Loading, Panel, Stat } from "@/components/admin-kit"
import { usePageTitle } from "@/hooks/use-page-title"
import { fetchAudit, fetchOverview, uptime, when, ACTIONS } from "@/lib/admin"

const n = (v: number | undefined) => (v === undefined ? "-" : v.toLocaleString())

/** /admin: the state of things at a glance, refreshed every half minute. */
export default function AdminOverview() {
  usePageTitle("Admin")
  const o = useQuery({ queryKey: ["admin", "overview"], queryFn: fetchOverview, refetchInterval: 30_000 })
  const audit = useQuery({ queryKey: ["admin", "audit", ""], queryFn: () => fetchAudit() })
  const d = o.data
  return (
    <>
      <AdminHeading title="Overview">
        {d && (
          <p className="font-mono text-xs text-muted-foreground">
            Matchmaker up {uptime(d.uptime_s)} · {d.memory_mb} MB · accounts {d.accounts} · release{" "}
            {d.release?.version ?? "none"}
          </p>
        )}
      </AdminHeading>
      <Loading what="figures" error={o.error} />
      {d?.db.error && <p className="mt-4 text-sm text-destructive">Database: {d.db.error}</p>}
      {d && (
        <>
          <Panel title="Right now">
            <dl className="grid grid-cols-2 gap-6 sm:grid-cols-4">
              <Stat label="Battles listed" value={n(d.lobbies.lobbies)} />
              <Stat label="Players in them" value={n(d.lobbies.players)} />
              <Stat label="Broadcasts kept" value={d.replays.enabled ? n(d.replays.count) : "off"} />
              <Stat
                label="Distinct errors"
                value={n(d.errors.distinct)}
                hint={`${n(d.errors.received)} reports since the matchmaker started`}
              />
            </dl>
          </Panel>
          <Panel title="Players">
            <dl className="grid grid-cols-2 gap-6 sm:grid-cols-4">
              <Stat label="Accounts" value={n(d.db.players)} />
              <Stat label="New this week" value={n(d.db.new_players_7d)} />
              <Stat label="Played this week" value={n(d.db.active_players_7d)} />
              <Stat label="Suspended" value={n(d.db.suspended)} hint={`${n(d.db.hidden)} hidden`} />
            </dl>
          </Panel>
          <Panel title="Battles and health">
            <dl className="grid grid-cols-2 gap-6 sm:grid-cols-4">
              <Stat label="Battles, 24 h" value={n(d.db.battles_24h)} hint={`${n(d.db.battles_7d)} this week`} />
              <Stat label="Crashes, 24 h" value={n(d.db.crashes_24h)} hint={`${n(d.db.crashes_7d)} this week`} />
              <Stat label="Perf reports, 24 h" value={n(d.db.perf_24h)} />
              <Stat label="Slow runs, 24 h" value={n(d.db.slow_24h)} />
            </dl>
          </Panel>
        </>
      )}
      <Panel
        title="Latest changes"
        action={
          <Link to="/admin/audit" className="text-xs text-muted-foreground hover:text-foreground">
            Audit log →
          </Link>
        }
      >
        <Loading what="changes" error={audit.error} empty={audit.data?.entries.length === 0} />
        <ul className="space-y-2 text-sm">
          {audit.data?.entries.slice(0, 6).map((e) => (
            <li key={e.id} className="flex gap-3">
              <span className="w-28 shrink-0 font-mono text-xs text-muted-foreground">{when(e.at)}</span>
              <span>
                <span className="text-foreground">{e.actor}</span>{" "}
                <span className="text-muted-foreground">{(ACTIONS[e.action] ?? e.action).toLowerCase()}</span>{" "}
                {e.target}
              </span>
            </li>
          ))}
        </ul>
      </Panel>
    </>
  )
}
