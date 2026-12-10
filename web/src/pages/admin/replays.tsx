import { useQuery, useQueryClient } from "@tanstack/react-query"
import { Link } from "react-router"
import { AdminHeading, AdminTable, Confirm, Loading, Td, Th } from "@/components/admin-kit"
import { canWrite, useWho } from "@/hooks/use-who"
import { Badge } from "@/components/ui/badge"
import { usePageTitle } from "@/hooks/use-page-title"
import { deleteReplay, fetchReplays, when } from "@/lib/admin"
import { duration } from "@/lib/reports"

/** /admin/replays: the battle broadcasts the matchmaker keeps (a week), to watch or remove. */
export default function AdminReplays() {
  usePageTitle("Broadcasts · Admin")
  const who = useWho()
  const client = useQueryClient()
  const q = useQuery({ queryKey: ["admin", "replays"], queryFn: fetchReplays })
  return (
    <>
      <AdminHeading title="Broadcasts" />
      <p className="mt-3 max-w-2xl text-sm text-muted-foreground">
        Public battles their hosts broadcast, kept for a week for anyone to watch.
      </p>
      {q.data && !q.data.enabled && (
        <p className="mt-6 text-muted-foreground">Recording is switched off on this matchmaker (no REPLAY_DIR).</p>
      )}
      <Loading what="broadcasts" error={q.error} empty={q.data?.enabled && q.data.replays.length === 0} />
      {!!q.data?.replays.length && (
        <div className="mt-6">
          <AdminTable
            head={
              <>
                <Th>Started</Th>
                <Th>Battle</Th>
                <Th>Host</Th>
                <Th right>Length</Th>
                <Th>State</Th>
                <Th>Version</Th>
                {canWrite(who) && <Th />}
              </>
            }
          >
            {q.data.replays.map((r) => (
              <tr key={r.id} className="hover:bg-muted/40">
                <Td mono>{when(r.created)}</Td>
                <Td>
                  <Link to={`/watch/${r.id}`} className="hover:text-primary">
                    {r.name}
                  </Link>
                </Td>
                <Td>{r.host}</Td>
                <Td right mono>
                  {duration(r.duration)}
                </Td>
                <Td>
                  <Badge variant={r.status === "live" ? "default" : "outline"}>{r.status}</Badge>
                </Td>
                <Td mono>{r.version}</Td>
                {canWrite(who) && (
                  <Td right>
                    <Confirm
                      size="xs"
                      destructive
                      label="Delete…"
                      title={`Delete the broadcast of "${r.name}"?`}
                      description="Its recording is removed from the matchmaker for good, and nobody can watch it any more."
                      confirm="Delete"
                      run={async () => {
                        await deleteReplay(r.id)
                        await client.invalidateQueries({ queryKey: ["admin"] })
                      }}
                    />
                  </Td>
                )}
              </tr>
            ))}
          </AdminTable>
        </div>
      )}
    </>
  )
}
