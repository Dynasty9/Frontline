import { ArrowLeftIcon } from "@phosphor-icons/react"
import { useQuery, useQueryClient } from "@tanstack/react-query"
import { useState } from "react"
import { Link, useParams } from "react-router"
import { AdminHeading, Confirm, Loading, Panel, Stat } from "@/components/admin-kit"
import { canWrite, useWho } from "@/hooks/use-who"
import { PlayerAvatar } from "@/components/player-avatar"
import { Input } from "@/components/ui/input"
import { usePageTitle } from "@/hooks/use-page-title"
import { type AdminPlayer, fetchPlayer, rankOf, suspendedFor, updatePlayer, when } from "@/lib/admin"
import { rankName } from "@/lib/insignia"
import { playerPath } from "@/lib/players"
import { BattleTable } from "@/pages/admin/battles"
import { Standing } from "@/pages/admin/players"

/** /admin/players/:id: one account, everything about it, and what a developer may do to it. */
export default function AdminPlayerPage() {
  const { id = "" } = useParams()
  const q = useQuery({ queryKey: ["admin", "player", id], queryFn: () => fetchPlayer(id) })
  usePageTitle(`${q.data?.player.callsign ?? "Player"} · Admin`)
  const p = q.data?.player
  return (
    <>
      <Link
        to="/admin/players"
        className="inline-flex items-center gap-1 text-xs text-muted-foreground hover:text-foreground"
      >
        <ArrowLeftIcon /> All players
      </Link>
      <Loading what="player" error={q.error} />
      {p && (
        <>
          <div className="mt-4 flex items-center gap-4">
            <PlayerAvatar icon={p.icon} avatar={p.avatar} className="size-14" />
            <div className="min-w-0">
              <AdminHeading title={p.callsign} />
              <p className="mt-2 font-mono text-xs text-muted-foreground">
                {p.email} · {p.id}
              </p>
            </div>
          </div>
          <div className="mt-4">
            <Standing p={p} />
          </div>
          {p.suspended && (
            <p className="mt-3 text-sm text-destructive">
              Suspended {suspendedFor(p.suspended)}
              {p.suspended.reason ? `: ${p.suspended.reason}` : ""}
            </p>
          )}
          <dl className="mt-8 grid grid-cols-2 gap-6 sm:grid-cols-5">
            <Stat label="Rank" value={rankOf(p.xp)} hint={rankName(rankOf(p.xp))} />
            <Stat label="XP" value={p.xp.toLocaleString()} />
            <Stat label="Battles" value={p.battles} hint={`${p.wins} won · ${p.records} on record`} />
            <Stat label="Joined" value={<span className="text-xl">{when(p.joined)}</span>} />
            <Stat label="Last sign-in" value={<span className="text-xl">{when(p.last_sign_in)}</span>} />
          </dl>
          <p className="mt-6 text-sm">
            {p.hidden ? (
              <span className="text-muted-foreground">Hidden from every public page.</span>
            ) : (
              <Link to={playerPath(p.callsign)} className="text-primary hover:underline">
                Their public page →
              </Link>
            )}
            {p.hide_history && <span className="ml-3 text-muted-foreground">(keeps their battles to themselves)</span>}
          </p>
          <Actions p={p} />
          <Panel title="Latest battles">
            <Loading what="battles" empty={q.data?.battles.length === 0} />
            {!!q.data?.battles.length && <BattleTable battles={q.data.battles} who={false} />}
          </Panel>
        </>
      )}
    </>
  )
}

function Actions({ p }: { p: AdminPlayer }) {
  const who = useWho()
  const client = useQueryClient()
  const [name, setName] = useState(p.callsign)
  if (!canWrite(who)) return null
  const change = async (c: Parameters<typeof updatePlayer>[1]) => {
    await updatePlayer(p.id, c)
    await client.invalidateQueries({ queryKey: ["admin"] })
  }
  return (
    <Panel title="Moderate">
      <div className="flex flex-wrap items-center gap-2">
        {p.suspended ? (
          <Confirm
            label="Lift suspension"
            title={`Lift ${p.callsign}'s suspension?`}
            description="They can host, fight, earn XP and rename themselves again at once."
            confirm="Lift it"
            run={() => change({ suspend: null })}
          />
        ) : (
          <Confirm
            destructive
            label="Suspend…"
            title={`Suspend ${p.callsign}?`}
            description="They can still sign in and read their profile, which tells them why, but can't host, join as themselves, fight battles, earn XP or rename themselves."
            confirm="Suspend"
            reason="Told to the player, e.g. Team killing"
            length
            run={({ reason, length }) => change({ suspend: { ...length, reason } })}
          />
        )}
        <Confirm
          label={p.hidden ? "Unhide" : "Hide…"}
          title={p.hidden ? `Show ${p.callsign} again?` : `Hide ${p.callsign}?`}
          description={
            p.hidden
              ? "Their page, battles and place on the leaderboards come back."
              : "Their page, battles and place on the leaderboards disappear for everyone else. Their account carries on."
          }
          confirm={p.hidden ? "Unhide" : "Hide"}
          destructive={!p.hidden}
          run={() => change({ hidden: !p.hidden })}
        />
        <span className="mx-2 h-6 w-px bg-border" />
        <Input
          aria-label="New callsign"
          value={name}
          onChange={(e) => setName(e.target.value)}
          className="w-44"
          maxLength={20}
        />
        <Confirm
          label="Rename…"
          title={`Rename ${p.callsign} to ${name.trim()}?`}
          description="Their old callsign is free for anyone to take. Links to their old page stop working."
          confirm="Rename"
          disabled={!name.trim() || name.trim() === p.callsign}
          run={() => change({ callsign: name.trim() })}
        />
      </div>
    </Panel>
  )
}
