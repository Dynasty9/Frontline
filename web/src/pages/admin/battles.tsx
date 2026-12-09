import { useInfiniteQuery } from "@tanstack/react-query"
import { Link } from "react-router"
import { AdminHeading, AdminTable, Loading, Td, Th } from "@/components/admin-kit"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { usePageTitle } from "@/hooks/use-page-title"
import { type AdminBattle, fetchBattles, when } from "@/lib/admin"
import { duration } from "@/lib/reports"

/** /admin/battles: every battle a signed-in player fought, newest first, whoever's it is. */
export default function AdminBattles() {
  usePageTitle("Battles · Admin")
  const q = useInfiniteQuery({
    queryKey: ["admin", "battles"],
    queryFn: ({ pageParam }) => fetchBattles(pageParam),
    initialPageParam: "",
    getNextPageParam: (last) => (last.more ? (last.battles.at(-1)?.played_at ?? undefined) : undefined),
  })
  const battles = q.data?.pages.flatMap((p) => p.battles) ?? []
  return (
    <>
      <AdminHeading title="Battles" />
      <p className="mt-3 max-w-2xl text-sm text-muted-foreground">
        Every battle fought signed in, as each player&apos;s own game reported it.
      </p>
      <Loading what="battles" error={q.error} empty={q.isSuccess && battles.length === 0} />
      {battles.length > 0 && (
        <div className="mt-6">
          <BattleTable battles={battles} />
        </div>
      )}
      {q.hasNextPage && (
        <Button
          className="mt-6"
          variant="outline"
          size="sm"
          disabled={q.isFetchingNextPage}
          onClick={() => q.fetchNextPage()}
        >
          Older battles
        </Button>
      )}
    </>
  )
}

const MODES: Record<string, string> = { skirmish: "Skirmish", coop: "Co-op", pvp: "Versus", mission: "Mission" }

/** Battles in a table; `who` adds whose they were. */
export function BattleTable({ battles, who = true }: { battles: AdminBattle[]; who?: boolean }) {
  return (
    <AdminTable
      head={
        <>
          <Th>When</Th>
          {who && <Th>Player</Th>}
          <Th>Battle</Th>
          <Th>Result</Th>
          <Th right>Length</Th>
          <Th right>Kills / lost</Th>
          <Th right>Score</Th>
          <Th>Version</Th>
        </>
      }
    >
      {battles.map((b) => (
        <tr key={b.id} className="hover:bg-muted/40">
          <Td mono>
            <Link to={`/admin/battles/${b.id}`} className="hover:text-primary">
              {when(b.played_at)}
            </Link>
          </Td>
          {who && (
            <Td>
              <Link to={`/admin/players/${b.user_id}`} className="hover:text-primary">
                {b.callsign || "(gone)"}
              </Link>
            </Td>
          )}
          <Td>
            <Link to={`/admin/battles/${b.id}`} className="hover:text-primary">
              {b.title || MODES[b.mode] || b.mode}
            </Link>
            <span className="ml-2 text-xs text-muted-foreground">{MODES[b.mode] ?? b.mode}</span>
          </Td>
          <Td>
            <Badge variant={b.result === "victory" ? "default" : "outline"}>
              {b.result === "victory" ? "Victory" : "Defeat"}
            </Badge>
          </Td>
          <Td right mono>
            {duration(b.duration_s)}
          </Td>
          <Td right mono>
            {b.kills} / {b.lost}
          </Td>
          <Td right mono>
            {b.score.toLocaleString()}
          </Td>
          <Td mono>{b.game_version || "-"}</Td>
        </tr>
      ))}
    </AdminTable>
  )
}
