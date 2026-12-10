import { MagnifyingGlassIcon } from "@phosphor-icons/react"
import { keepPreviousData, useQuery } from "@tanstack/react-query"
import { Link, useSearchParams } from "react-router"
import { AdminHeading, AdminTable, Loading, Td, Th } from "@/components/admin-kit"
import { PlayerAvatar } from "@/components/player-avatar"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { usePageTitle } from "@/hooks/use-page-title"
import { type AdminPlayer, fetchPlayers, rankOf, suspendedFor, when } from "@/lib/admin"

/** /admin/players: every account, newest first, or those matching a callsign, email or id. */
export default function AdminPlayers() {
  usePageTitle("Players · Admin")
  const [search, setSearch] = useSearchParams()
  const q = search.get("q") ?? ""
  const page = Math.max(1, Number(search.get("page")) || 1)
  const list = useQuery({
    queryKey: ["admin", "players", q, page],
    queryFn: () => fetchPlayers(q, page),
    placeholderData: keepPreviousData,
  })
  const pages = list.data ? Math.max(1, Math.ceil(list.data.total / list.data.per_page)) : 1
  return (
    <>
      <AdminHeading title="Players">
        {list.data && (
          <p className="font-mono text-xs text-muted-foreground">{list.data.total.toLocaleString()} found</p>
        )}
      </AdminHeading>
      <form
        className="mt-6 flex max-w-lg gap-2"
        onSubmit={(e) => {
          e.preventDefault()
          const v = String(new FormData(e.currentTarget).get("q") ?? "").trim()
          setSearch(v ? { q: v } : {})
        }}
      >
        <Input
          name="q"
          defaultValue={q}
          aria-label="Callsign, email or account id"
          placeholder="Callsign, email or account id"
        />
        <Button type="submit" variant="outline">
          <MagnifyingGlassIcon />
          Find
        </Button>
      </form>
      <Loading what="players" error={list.error} empty={list.data?.players.length === 0} />
      {!!list.data?.players.length && (
        <div className="mt-6">
          <AdminTable
            head={
              <>
                <Th>Player</Th>
                <Th>Email</Th>
                <Th>Joined</Th>
                <Th>Last sign-in</Th>
                <Th right>Rank</Th>
                <Th right>Battles</Th>
                <Th>Standing</Th>
              </>
            }
          >
            {list.data.players.map((p) => (
              <PlayerRow key={p.id} p={p} />
            ))}
          </AdminTable>
        </div>
      )}
      {pages > 1 && (
        <div className="mt-6 flex items-center gap-3">
          <Button
            size="sm"
            variant="outline"
            disabled={page <= 1}
            onClick={() => setSearch({ ...(q ? { q } : {}), page: String(page - 1) })}
          >
            Newer
          </Button>
          <span className="font-mono text-xs text-muted-foreground">
            Page {page} of {pages}
          </span>
          <Button
            size="sm"
            variant="outline"
            disabled={page >= pages}
            onClick={() => setSearch({ ...(q ? { q } : {}), page: String(page + 1) })}
          >
            Older
          </Button>
        </div>
      )}
    </>
  )
}

export function Standing({ p }: { p: AdminPlayer }) {
  return (
    <span className="flex flex-wrap gap-1">
      {p.admin && <Badge>Developer</Badge>}
      {p.suspended && <Badge variant="destructive">Suspended {suspendedFor(p.suspended)}</Badge>}
      {p.hidden && <Badge variant="secondary">Hidden</Badge>}
      {!p.admin && !p.suspended && !p.hidden && <span className="text-xs text-muted-foreground">Good</span>}
    </span>
  )
}

function PlayerRow({ p }: { p: AdminPlayer }) {
  return (
    <tr className="hover:bg-muted/40">
      <Td>
        <Link to={`/admin/players/${p.id}`} className="flex items-center gap-2.5 font-medium hover:text-primary">
          <PlayerAvatar icon={p.icon} avatar={p.avatar} className="size-7" />
          {p.callsign}
        </Link>
      </Td>
      <Td mono>{p.email}</Td>
      <Td mono>{when(p.joined)}</Td>
      <Td mono>{when(p.last_sign_in)}</Td>
      <Td right mono>
        {rankOf(p.xp)}
      </Td>
      <Td right mono>
        {p.battles}
      </Td>
      <Td>
        <Standing p={p} />
      </Td>
    </tr>
  )
}
