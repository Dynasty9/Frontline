import { useQuery, useQueryClient } from "@tanstack/react-query"
import { useState } from "react"
import { Link } from "react-router"
import { AdminHeading, AdminTable, Confirm, Loading, Panel, Td, Th } from "@/components/admin-kit"
import { canWrite, useWho } from "@/hooks/use-who"
import { Badge } from "@/components/ui/badge"
import { Input } from "@/components/ui/input"
import { usePageTitle } from "@/hooks/use-page-title"
import { type AdminLobby, banIp, fetchIpBans, fetchLobbies, takeDownLobby, unbanIp, when } from "@/lib/admin"

const MODE: Record<string, string> = { coop: "Co-op", versus: "Versus", mission: "Mission" }

/** /admin/lobbies: every battle listed now, with its host's address, and the banned addresses. */
export default function AdminLobbies() {
  usePageTitle("Lobbies · Admin")
  const who = useWho()
  const lobbies = useQuery({ queryKey: ["admin", "lobbies"], queryFn: fetchLobbies, refetchInterval: 10_000 })
  return (
    <>
      <AdminHeading title="Lobbies">
        <p className="font-mono text-xs text-muted-foreground">Refreshed every 10 s</p>
      </AdminHeading>
      <Loading what="battles listed" error={lobbies.error} empty={lobbies.data?.length === 0} />
      {!!lobbies.data?.length && (
        <div className="mt-6">
          <AdminTable
            head={
              <>
                <Th>Battle</Th>
                <Th>Host</Th>
                <Th>Address</Th>
                <Th right>Players</Th>
                <Th>State</Th>
                <Th>Version</Th>
                <Th>Last heard</Th>
                {canWrite(who) && <Th />}
              </>
            }
          >
            {lobbies.data.map((l) => (
              <LobbyRow key={l.id} l={l} write={canWrite(who)} />
            ))}
          </AdminTable>
        </div>
      )}
      <IpBans />
    </>
  )
}

function LobbyRow({ l, write }: { l: AdminLobby; write: boolean }) {
  const client = useQueryClient()
  return (
    <tr className="hover:bg-muted/40">
      <Td>
        <div className="font-medium">{l.name}</div>
        <div className="text-xs text-muted-foreground">
          {MODE[l.mode] ?? "Battle"}
          {l.mission ? ` · ${l.mission}` : ""}
          {l.locked ? " · password" : ""}
        </div>
      </Td>
      <Td>
        {l.user_id ? (
          <Link to={`/admin/players/${l.user_id}`} className="hover:text-primary">
            {l.host}
          </Link>
        ) : (
          <span>
            {l.host} <span className="text-xs text-muted-foreground">(guest)</span>
          </span>
        )}
      </Td>
      <Td mono>
        {l.address}:{l.port}
        <div className="text-muted-foreground">NAT {l.nat}</div>
      </Td>
      <Td right mono>
        {l.players}/{l.max_players}
        {l.spectators ? ` +${l.spectators}` : ""}
      </Td>
      <Td>
        <Badge variant={l.in_game ? "default" : "outline"}>{l.in_game ? "In battle" : "In lobby"}</Badge>
      </Td>
      <Td mono>{l.version || "-"}</Td>
      <Td mono>{when(l.seen)}</Td>
      {write && (
        <Td right>
          <span className="flex justify-end gap-1">
            <Confirm
              size="xs"
              destructive
              label="Take down…"
              title={`Take down "${l.name}"?`}
              description={`It leaves the battle list now, and ${l.host}'s game (from ${l.address}) can't list a battle again for 15 minutes. Players already in it play on.`}
              confirm="Take down"
              run={async () => {
                await takeDownLobby(l.id, 15)
                await client.invalidateQueries({ queryKey: ["admin"] })
              }}
            />
            <Confirm
              size="xs"
              destructive
              label="Ban address…"
              title={`Ban ${l.address}?`}
              description="This address can't host, join, find a match or sign up while the ban lasts, and the battle is taken down now. Several people may share an address."
              confirm="Ban and take down"
              reason="Shown to them, e.g. Offensive lobby names"
              length
              run={async ({ reason, length }) => {
                await banIp(l.address, reason, length)
                await takeDownLobby(l.id, 0)
                await client.invalidateQueries({ queryKey: ["admin"] })
              }}
            />
          </span>
        </Td>
      )}
    </tr>
  )
}

function IpBans() {
  const who = useWho()
  const client = useQueryClient()
  const bans = useQuery({ queryKey: ["admin", "ip-bans"], queryFn: fetchIpBans })
  const [ip, setIp] = useState("")
  // (when the page opened: a ban that runs out while it's open still reads as on)
  const [now] = useState(() => Date.now())
  return (
    <Panel title="Banned addresses">
      {canWrite(who) && (
        <div className="mb-4 flex max-w-lg items-center gap-2">
          <Input
            aria-label="IP address to ban"
            placeholder="IP address"
            value={ip}
            onChange={(e) => setIp(e.target.value)}
          />
          <Confirm
            destructive
            label="Ban…"
            title={`Ban ${ip.trim() || "this address"}?`}
            description="It can't host, join, find a match or sign up while the ban lasts."
            confirm="Ban"
            reason="Shown to them"
            length
            run={async ({ reason, length }) => {
              await banIp(ip.trim(), reason, length)
              setIp("")
              await client.invalidateQueries({ queryKey: ["admin"] })
            }}
          />
        </div>
      )}
      <Loading what="banned addresses" error={bans.error} empty={bans.data?.length === 0} />
      {!!bans.data?.length && (
        <AdminTable
          head={
            <>
              <Th>Address</Th>
              <Th>Reason</Th>
              <Th>Until</Th>
              <Th>By</Th>
              <Th>When</Th>
              {canWrite(who) && <Th />}
            </>
          }
        >
          {bans.data.map((b) => {
            const over = b.until && b.until !== "infinity" && Date.parse(b.until) <= now
            return (
              <tr key={b.ip} className={over ? "text-muted-foreground" : ""}>
                <Td mono>{b.ip}</Td>
                <Td>{b.reason || "-"}</Td>
                <Td mono>{b.until === "infinity" || !b.until ? "For good" : over ? "Ended" : when(b.until)}</Td>
                <Td>{b.added_by}</Td>
                <Td mono>{when(b.added_at)}</Td>
                {canWrite(who) && (
                  <Td right>
                    <Confirm
                      size="xs"
                      label="Unban"
                      title={`Unban ${b.ip}?`}
                      description="It can host, join and sign up again at once."
                      confirm="Unban"
                      run={async () => {
                        await unbanIp(b.ip)
                        await client.invalidateQueries({ queryKey: ["admin"] })
                      }}
                    />
                  </Td>
                )}
              </tr>
            )
          })}
        </AdminTable>
      )}
    </Panel>
  )
}
