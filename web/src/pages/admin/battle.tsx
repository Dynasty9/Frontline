import { ArrowLeftIcon } from "@phosphor-icons/react"
import { useQuery } from "@tanstack/react-query"
import { Link, useParams } from "react-router"
import { AdminHeading, Loading, Panel, Stat } from "@/components/admin-kit"
import { usePageTitle } from "@/hooks/use-page-title"
import { fetchBattle, when } from "@/lib/admin"
import { duration } from "@/lib/reports"

/** /admin/battles/:id: one battle on the record, with the after-action report the player's game sent. */
export default function AdminBattlePage() {
  const { id = "" } = useParams()
  const q = useQuery({ queryKey: ["admin", "battle", id], queryFn: () => fetchBattle(id) })
  const b = q.data
  usePageTitle(`${b?.title || "Battle"} · Admin`)
  return (
    <>
      <Link
        to="/admin/battles"
        className="inline-flex items-center gap-1 text-xs text-muted-foreground hover:text-foreground"
      >
        <ArrowLeftIcon /> All battles
      </Link>
      <Loading what="battle" error={q.error} />
      {b && (
        <>
          <div className="mt-4">
            <AdminHeading title={b.title || b.mode} />
            <p className="mt-2 font-mono text-xs text-muted-foreground">
              {when(b.played_at)} ·{" "}
              <Link to={`/admin/players/${b.user_id}`} className="text-primary hover:underline">
                {b.callsign || b.user_id}
              </Link>{" "}
              · {b.mode}
              {b.mission ? ` · ${b.mission}` : ""} · side {b.side + 1} · v{b.game_version || "?"} · {b.id}
            </p>
          </div>
          <dl className="mt-8 grid grid-cols-2 gap-6 sm:grid-cols-6">
            <Stat label="Result" value={b.result === "victory" ? "Victory" : "Defeat"} />
            <Stat label="Length" value={duration(b.duration_s)} />
            <Stat label="Score" value={b.score.toLocaleString()} />
            <Stat label="Rating" value={Math.round(b.rating)} />
            <Stat label="Kills / lost" value={`${b.kills} / ${b.lost}`} />
            <Stat label="Vehicles" value={`${b.veh_kills} / ${b.veh_lost}`} />
          </dl>
          <Panel title="The player's figures">
            <pre tabIndex={0} className="max-h-96 overflow-auto bg-muted/40 p-3 font-mono text-xs">
              {JSON.stringify(b.me ?? {}, null, 2)}
            </pre>
          </Panel>
          <Panel title="After-action report (as sent)">
            <pre tabIndex={0} className="max-h-[32rem] overflow-auto bg-muted/40 p-3 font-mono text-xs">
              {JSON.stringify(b.report ?? {}, null, 2)}
            </pre>
          </Panel>
        </>
      )}
    </>
  )
}
