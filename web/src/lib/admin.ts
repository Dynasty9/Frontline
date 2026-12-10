import { accountCall } from "@/lib/account"
import { MATCHMAKER_URL } from "@/lib/config"
import { RANKS } from "@/lib/insignia"
import { savedToken } from "@/lib/reports"

// The admin pages' data: the matchmaker's /admin routes (matchmaker/src/server.js
// and admin.js). They answer a signed-in account the database lists as a
// developer, an admin API key, or the reports token, and the matchmaker checks
// every call: the site only decides what to show. A key or token typed into
// the page stays in this browser (the same place /reports kept its token).

export class AdminError extends Error {
  status: number
  constructor(message: string, status: number) {
    super(message)
    this.status = status
  }
}

/** A call to the admin routes, with the saved key or token if there is one, else as the signed-in account. */
export async function adminCall<T>(method: string, path: string, body?: unknown): Promise<T> {
  const token = savedToken()
  if (!token) {
    try {
      return await accountCall<T>(method, path, body)
    } catch (e) {
      throw new AdminError((e as Error).message, (e as { status?: number }).status ?? 0)
    }
  }
  let res: Response
  try {
    res = await fetch(MATCHMAKER_URL + path, {
      method,
      headers: {
        Accept: "application/json",
        Authorization: `Bearer ${token}`,
        ...(body === undefined ? {} : { "Content-Type": "application/json" }),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
    })
  } catch {
    throw new AdminError("Can't reach the matchmaker. Try again in a moment.", 0)
  }
  const data = await res.json().catch(() => null)
  if (!res.ok)
    throw new AdminError(
      typeof data?.error === "string" ? data.error : `The matchmaker answered ${res.status}.`,
      res.status
    )
  return data as T
}

export const adminGet = <T>(path: string) => adminCall<T>("GET", path)

export type Who = { via: "account" | "key" | "token"; name: string; scope: "read" | "write" }

export type Suspension = { until: string | null; forever: boolean; reason: string }

export type Overview = {
  accounts: string
  store: string
  reports_store: string
  release: { version: string; published: string | null; url: string | null } | null
  uptime_s: number
  memory_mb: number
  lobbies: { lobbies: number; players: number }
  replays: { enabled: boolean; count: number }
  errors: { received: number; distinct: number }
  db: Partial<
    Record<
      | "players"
      | "new_players_7d"
      | "active_players_7d"
      | "battles_24h"
      | "battles_7d"
      | "suspended"
      | "hidden"
      | "crashes_24h"
      | "crashes_7d"
      | "perf_24h"
      | "slow_24h",
      number
    >
  > & { error?: string }
}

export type AdminPlayer = {
  id: string
  callsign: string
  email: string
  joined: string | null
  last_sign_in: string | null
  icon: string | null
  avatar: string | null
  xp: number
  battles: number
  wins: number
  hidden: boolean
  hide_history: boolean
  suspended: Suspension | null
  admin: boolean
  records: number
  last_battle: string | null
}

export type AdminBattle = {
  id: string
  user_id: string
  callsign: string
  played_at: string
  game_version: string
  mode: string
  mission: string
  title: string
  side: number
  result: "victory" | "defeat"
  duration_s: number
  rating: number
  score: number
  kills: number
  lost: number
  veh_kills: number
  veh_lost: number
  report?: Record<string, unknown>
  me?: Record<string, unknown>
}

export type AdminLobby = {
  id: string
  name: string
  host: string
  verified: boolean
  players: number
  max_players: number
  in_game: boolean
  mode: string
  mission: string
  teams: [number, number]
  spectators: number
  locked: boolean
  version: string
  nat: string
  age: number
  address: string
  lan: string
  port: number
  user_id: string | null
  created: string
  seen: string
}

export type IpBan = { ip: string; reason: string; until: string | null; added_by: string; added_at: string }

export type ApiKey = {
  id: string
  name: string
  prefix: string
  scope: "read" | "write"
  created_at: string
  last_used_at: string | null
  revoked_at: string | null
}

export type AuditEntry = {
  id: number
  at: string
  actor: string
  via: "account" | "key" | "token"
  action: string
  target: string
  detail: Record<string, unknown>
}

export type ErrorEntry = {
  id: string
  kind: string
  message: string
  where: string
  count: number
  sessions: number
  context: string
  backtrace: string[]
  first: string
  last: string
  /** how often, by game version, OS, graphics card and driver */
  versions: Record<string, number>
  os: Record<string, number>
  gpus: Record<string, number>
  drivers: Record<string, number>
}

export type AdminReplay = {
  id: string
  name: string
  host: string
  version: string
  created: number
  duration: number
  status: "live" | "complete" | "interrupted"
}

/** How long to suspend or ban for, as the routes take it. */
export type Length = { days: number } | { forever: true }

export const LENGTHS: { label: string; value: Length }[] = [
  { label: "1 day", value: { days: 1 } },
  { label: "7 days", value: { days: 7 } },
  { label: "30 days", value: { days: 30 } },
  { label: "For good", value: { forever: true } },
]

export const fetchWho = () => adminGet<Who>("/admin/me")
export const fetchOverview = () => adminGet<Overview>("/admin/overview")
export const fetchPlayers = (q: string, page: number) =>
  adminGet<{ players: AdminPlayer[]; total: number; page: number; per_page: number }>(
    `/admin/players?page=${page}${q ? `&q=${encodeURIComponent(q)}` : ""}`
  )
export const fetchPlayer = (id: string) =>
  adminGet<{ player: AdminPlayer; battles: AdminBattle[] }>(`/admin/players/${encodeURIComponent(id)}`)
export const updatePlayer = (
  id: string,
  change: { callsign?: string; hidden?: boolean; suspend?: (Length & { reason: string }) | null }
) => adminCall<{ player: AdminPlayer }>("PATCH", `/admin/players/${encodeURIComponent(id)}`, change)
export const fetchBattles = (before = "") =>
  adminGet<{ battles: AdminBattle[]; more: boolean }>(
    `/admin/battles?limit=50${before ? `&before=${encodeURIComponent(before)}` : ""}`
  )
export const fetchBattle = (id: string) =>
  adminGet<{ battle: AdminBattle }>(`/admin/battles/${encodeURIComponent(id)}`).then((r) => r.battle)
export const fetchLobbies = () => adminGet<{ lobbies: AdminLobby[] }>("/admin/lobbies").then((r) => r.lobbies)
export const takeDownLobby = (id: string, holdMinutes: number) =>
  adminCall<{ ok: true }>("DELETE", `/admin/lobbies/${encodeURIComponent(id)}?hold=${holdMinutes}`)
export const fetchIpBans = () => adminGet<{ bans: IpBan[] }>("/admin/ip-bans").then((r) => r.bans)
export const banIp = (ip: string, reason: string, length: Length) =>
  adminCall<{ ban: IpBan }>("POST", "/admin/ip-bans", { ip, reason, ...length })
export const unbanIp = (ip: string) => adminCall<{ ok: true }>("DELETE", `/admin/ip-bans/${encodeURIComponent(ip)}`)
export const fetchReplays = () => adminGet<{ enabled: boolean; replays: AdminReplay[] }>("/admin/replays")
export const deleteReplay = (id: string) =>
  adminCall<{ ok: true }>("DELETE", `/admin/replays/${encodeURIComponent(id)}`)
export const fetchErrors = () => adminGet<{ received: number; errors: ErrorEntry[] }>("/admin/errors")
export const fetchKeys = () => adminGet<{ keys: ApiKey[] }>("/admin/keys").then((r) => r.keys)
export const createKey = (name: string, scope: "read" | "write") =>
  adminCall<{ key: string; row: ApiKey }>("POST", "/admin/keys", { name, scope })
export const revokeKey = (id: string) => adminCall<{ ok: true }>("DELETE", `/admin/keys/${encodeURIComponent(id)}`)
export const fetchAudit = (before = "") =>
  adminGet<{ entries: AuditEntry[] }>(`/admin/audit?limit=100${before ? `&before=${encodeURIComponent(before)}` : ""}`)

/** Where agents connect: the matchmaker's MCP server. */
export const MCP_URL = `${MATCHMAKER_URL}/mcp`

/** "for good", "until 16 Dec", or "" when not suspended. */
export function suspendedFor(s: Suspension | null | undefined): string {
  if (!s) return ""
  if (s.forever) return "for good"
  return `until ${new Date(s.until ?? "").toLocaleDateString(undefined, { day: "numeric", month: "short" })}`
}

/** "3 h 20 min", "2 d 4 h", "45 s" */
export function uptime(s: number): string {
  const d = Math.floor(s / 86400)
  const h = Math.floor((s % 86400) / 3600)
  const m = Math.floor((s % 3600) / 60)
  if (d) return `${d} d ${h} h`
  if (h) return `${h} h ${m} min`
  return m ? `${m} min` : `${Math.round(s)} s`
}

/** "12 Dec, 14:05" in the reader's own time */
export const when = (iso: string | number | null | undefined) =>
  iso === null || iso === undefined || iso === ""
    ? "-"
    : new Date(iso).toLocaleString(undefined, { month: "short", day: "numeric", hour: "2-digit", minute: "2-digit" })

/** What an audit entry's action says, for people. */
export const ACTIONS: Record<string, string> = {
  "player.rename": "Renamed",
  "player.hide": "Hid",
  "player.unhide": "Unhid",
  "player.suspend": "Suspended",
  "player.unsuspend": "Lifted suspension of",
  "ip.ban": "Banned address",
  "ip.unban": "Unbanned address",
  "lobby.takedown": "Took down lobby",
  "replay.delete": "Deleted recording",
  "key.create": "Made API key",
  "key.revoke": "Revoked API key",
}

/** The rank a player's XP has reached. */
export const rankOf = (xp: number) => RANKS.findLast((r) => r.xp <= xp)?.rank ?? 0
