import type { Meta, StoryObj } from "@storybook/react-vite"
import { expect, userEvent, waitFor, within } from "storybook/test"
import type { AdminBattle, AdminLobby, AdminPlayer, ApiKey, AuditEntry, Overview } from "@/lib/admin"
import { health, player } from "@/test/fixtures"
import { mockMatchmaker, signedIn } from "@/test/network"
import { loadPage } from "@/test/load-page"
import { SiteAt } from "@/test/router"

// /admin: the developers' pages, as a signed-in developer sees them (the
// matchmaker's /admin routes stood in for), and as anyone else does.
const meta = {
  title: "Pages/Admin",
  component: SiteAt,
  parameters: { layout: "fullscreen", router: false },
  loaders: [loadPage],
  args: { path: "/admin" },
} satisfies Meta<typeof SiteAt>

export default meta
type Story = StoryObj<typeof meta>

const dev = { ...player, admin: true }
const who = { via: "account", name: "Raven", scope: "write" }

const overview: Overview = {
  accounts: "supabase",
  store: "supabase",
  reports_store: "supabase",
  release: { version: "2.5.0", published: "2026-12-09T06:32:01Z", url: null },
  uptime_s: 3 * 3600 + 1260,
  memory_mb: 84,
  lobbies: { lobbies: 3, players: 9 },
  replays: { enabled: true, count: 4 },
  errors: { received: 212, distinct: 17 },
  db: {
    players: 1284,
    new_players_7d: 96,
    active_players_7d: 311,
    battles_24h: 140,
    battles_7d: 902,
    suspended: 2,
    hidden: 1,
    crashes_24h: 3,
    crashes_7d: 11,
    perf_24h: 88,
    slow_24h: 9,
  },
}

const people: AdminPlayer[] = [
  {
    id: "5f0c1a2b-3c4d-4e5f-8a9b-0c1d2e3f4a5b",
    callsign: "Raven",
    email: "raven@example.test",
    joined: "2026-10-02T18:30:00Z",
    last_sign_in: "2026-12-09T20:11:00Z",
    icon: "r04",
    avatar: null,
    xp: 1350,
    battles: 23,
    wins: 14,
    hidden: false,
    hide_history: false,
    suspended: null,
    admin: true,
    records: 23,
    last_battle: "2026-12-09T19:40:00Z",
  },
  {
    id: "6a1b2c3d-4e5f-4a6b-9c7d-8e9f0a1b2c3d",
    callsign: "Grief Lord",
    email: "grief@example.test",
    joined: "2026-12-01T10:00:00Z",
    last_sign_in: "2026-12-09T18:00:00Z",
    icon: "s03",
    avatar: null,
    xp: 160,
    battles: 4,
    wins: 0,
    hidden: true,
    hide_history: false,
    suspended: { until: "2026-12-16T18:00:00Z", forever: false, reason: "Team killing" },
    admin: false,
    records: 4,
    last_battle: "2026-12-08T21:00:00Z",
  },
  {
    id: "7b2c3d4e-5f6a-4b7c-8d9e-0f1a2b3c4d5e",
    callsign: "Kite",
    email: "kite@example.test",
    joined: "2026-11-20T09:00:00Z",
    last_sign_in: null,
    icon: "s01",
    avatar: null,
    xp: 0,
    battles: 0,
    wins: 0,
    hidden: false,
    hide_history: true,
    suspended: null,
    admin: false,
    records: 0,
    last_battle: null,
  },
]

const battles: AdminBattle[] = [
  {
    id: "b1a2c3d4-e5f6-4a7b-8c9d-0e1f2a3b4c5d",
    user_id: people[0].id,
    callsign: "Raven",
    played_at: "2026-12-09T19:40:00Z",
    game_version: "2.5.0",
    mode: "skirmish",
    mission: "",
    title: "Skirmish vs AI",
    side: 0,
    result: "victory",
    duration_s: 1412,
    rating: 74,
    score: 2310,
    kills: 41,
    lost: 9,
    veh_kills: 3,
    veh_lost: 1,
  },
  {
    id: "c2b3d4e5-f6a7-4b8c-9d0e-1f2a3b4c5d6e",
    user_id: people[1].id,
    callsign: "Grief Lord",
    played_at: "2026-12-08T21:00:00Z",
    game_version: "2.5.0",
    mode: "coop",
    mission: "",
    title: "Co-op vs AI",
    side: 1,
    result: "defeat",
    duration_s: 610,
    rating: 12,
    score: 140,
    kills: 2,
    lost: 30,
    veh_kills: 0,
    veh_lost: 2,
  },
]

const lobbyList: AdminLobby[] = [
  {
    id: "a1b2c3d4e5f6",
    name: "FREE GOLD CLICK HERE",
    host: "Commander",
    verified: false,
    players: 1,
    max_players: 8,
    in_game: false,
    mode: "coop",
    mission: "",
    teams: [1, 0],
    spectators: 0,
    locked: false,
    version: "2.5.0",
    nat: "cone",
    age: 120,
    address: "203.0.113.9",
    lan: "",
    port: 7777,
    user_id: null,
    created: "2026-12-09T21:58:00Z",
    seen: "2026-12-09T22:00:00Z",
  },
  {
    id: "b2c3d4e5f6a1",
    name: "Raven's battle",
    host: "Raven",
    verified: true,
    players: 4,
    max_players: 8,
    in_game: true,
    mode: "versus",
    mission: "",
    teams: [2, 2],
    spectators: 1,
    locked: false,
    version: "2.5.0",
    nat: "open",
    age: 900,
    address: "198.51.100.4",
    lan: "192.168.1.20",
    port: 7777,
    user_id: people[0].id,
    created: "2026-12-09T21:45:00Z",
    seen: "2026-12-09T22:00:00Z",
  },
]

const keys: ApiKey[] = [
  {
    id: "d3c4e5f6-a7b8-4c9d-8e0f-1a2b3c4d5e6f",
    name: "Crash triage agent",
    prefix: "fla_Xk3v9Q",
    scope: "read",
    created_at: "2026-12-09T20:00:00Z",
    last_used_at: "2026-12-09T21:55:00Z",
    revoked_at: null,
  },
  {
    id: "e4d5f6a7-b8c9-4d0e-9f1a-2b3c4d5e6f7a",
    name: "Old script",
    prefix: "fla_P0qW2e",
    scope: "write",
    created_at: "2026-12-01T09:00:00Z",
    last_used_at: null,
    revoked_at: "2026-12-05T09:00:00Z",
  },
]

const audit: AuditEntry[] = [
  {
    id: 3,
    at: "2026-12-09T21:30:00Z",
    actor: "Raven",
    via: "account",
    action: "player.suspend",
    target: "Grief Lord (6a1b2c3d-4e5f-4a6b-9c7d-8e9f0a1b2c3d)",
    detail: { reason: "Team killing", until: "2026-12-16T18:00:00Z" },
  },
  {
    id: 2,
    at: "2026-12-09T21:00:00Z",
    actor: "key: Moderator bot",
    via: "key",
    action: "lobby.takedown",
    target: "Spam (f1e2d3c4b5a6)",
    detail: { hold_minutes: 15 },
  },
  {
    id: 1,
    at: "2026-12-09T20:00:00Z",
    actor: "Raven",
    via: "account",
    action: "key.create",
    target: "Crash triage agent (fla_Xk3v9Q…)",
    detail: { scope: "read" },
  },
]

const adminRoutes = {
  "GET /admin/me": who,
  "GET /admin/overview": overview,
  "GET /admin/audit": { entries: audit },
  "GET /admin/players": { players: people, total: people.length, page: 1, per_page: 50 },
  [`GET /admin/players/${people[1].id}`]: { player: people[1], battles: [battles[1]] },
  "GET /admin/battles": { battles, more: false },
  "GET /admin/lobbies": { lobbies: lobbyList },
  "GET /admin/ip-bans": {
    bans: [
      {
        ip: "192.0.2.77",
        reason: "Lobby spam",
        until: "infinity",
        added_by: "Raven",
        added_at: "2026-12-07T12:00:00Z",
      },
    ],
  },
  "GET /admin/keys": { keys },
  "POST /admin/keys": {
    key: "fla_9n2Kd8sQwErTyUiOpAsDfGhJkLzXcVbNm1234567890",
    row: { ...keys[0], name: "New agent" },
  },
}

const asDeveloper = [mockMatchmaker({ health, me: dev, admin: true, adminRoutes }), signedIn(dev)]

/** Signed out: sign in, or paste an API key. */
export const SignedOut: Story = {
  beforeEach: mockMatchmaker({ health }),
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByRole("heading", { level: 1, name: "Admin" })).toBeVisible()
    await expect(canvas.getByLabelText("Admin API key")).toBeVisible()
    // (the header has one too)
    await expect(canvas.getAllByRole("button", { name: "Sign in" })).toHaveLength(2)
  },
}

/** A player who isn't a developer is told so. */
export const NotADeveloper: Story = {
  beforeEach: [mockMatchmaker({ health, me: player }), signedIn(player)],
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByRole("alert")).toBeVisible()
  },
}

/** The overview: what's live, players, battles and health, and the latest changes. */
export const OverviewPage: Story = {
  name: "Overview",
  beforeEach: asDeveloper,
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByRole("heading", { level: 1, name: "Overview" })).toBeVisible()
    await expect(await canvas.findByText("1,284")).toBeVisible()
    await expect(canvas.getByRole("navigation", { name: "Admin" })).toBeVisible()
    await expect(canvas.getByText(/Signed in as Raven/)).toBeVisible()
    // the header's menu has the way in
    await userEvent.click(canvas.getByRole("button", { name: /Your account/ }))
    // (the menu fades in too)
    const admin = await within(document.body).findByRole("menuitem", { name: "Admin" })
    await waitFor(() => expect(admin).toBeVisible())
    await userEvent.keyboard("{Escape}")
    await waitFor(() => expect(within(document.body).queryByRole("menu")).toBeNull())
  },
}

export const Players: Story = {
  beforeEach: asDeveloper,
  args: { path: "/admin/players" },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByText("grief@example.test")).toBeVisible()
    await expect(canvas.getByText(/Suspended until/)).toBeVisible()
    await expect(canvas.getByText("Developer")).toBeVisible()
  },
}

/** One player, and suspending them goes through a dialog that asks how long and why. */
export const Player: Story = {
  beforeEach: asDeveloper,
  args: { path: `/admin/players/${people[1].id}` },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByRole("heading", { level: 1, name: "Grief Lord" })).toBeVisible()
    await expect(canvas.getByText(/Team killing/)).toBeVisible()
    await expect(canvas.getByRole("button", { name: "Lift suspension" })).toBeVisible()
    // renaming waits for a new name
    await expect(canvas.getByRole("button", { name: "Rename…" })).toBeDisabled()
    await userEvent.click(canvas.getByRole("button", { name: "Unhide" }))
    const dialog = await within(document.body).findByRole("dialog")
    // (the dialog fades in: wait for it rather than catch it half way)
    await waitFor(() => expect(within(dialog).getByText(/come back/)).toBeVisible())
    await userEvent.click(within(dialog).getByRole("button", { name: "Unhide" }))
    await waitFor(() => expect(within(document.body).queryByRole("dialog")).toBeNull(), { timeout: 3000 })
  },
}

export const Lobbies: Story = {
  beforeEach: asDeveloper,
  args: { path: "/admin/lobbies" },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByText("FREE GOLD CLICK HERE")).toBeVisible()
    await expect(canvas.getByText("203.0.113.9:7777")).toBeVisible()
    await expect(await canvas.findByText("Lobby spam")).toBeVisible()
    await userEvent.click(canvas.getAllByRole("button", { name: "Take down…" })[0])
    const dialog = await within(document.body).findByRole("dialog")
    await waitFor(() => expect(within(dialog).getByText(/can't list a battle again for 15 minutes/)).toBeVisible())
    await userEvent.click(within(dialog).getByRole("button", { name: "Cancel" }))
  },
}

export const Battles: Story = {
  beforeEach: asDeveloper,
  args: { path: "/admin/battles" },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByRole("link", { name: "Grief Lord" })).toBeVisible()
    await expect(canvas.getByText("23 min 32 s")).toBeVisible()
  },
}

/** API keys: made, shown once, with how an agent connects. */
export const Keys: Story = {
  beforeEach: asDeveloper,
  args: { path: "/admin/keys" },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByText("Crash triage agent")).toBeVisible()
    await expect(canvas.getByText(/Revoked/)).toBeVisible()
    await userEvent.type(canvas.getByLabelText("Name"), "New agent")
    await userEvent.click(canvas.getByRole("button", { name: "Make a key" }))
    await expect(await canvas.findByText(/won.t be shown again/)).toBeVisible()
    await expect(canvas.getAllByText(/fla_9n2Kd8sQ/).length).toBeGreaterThan(0)
    await expect(canvas.getByText(/list_reports/)).toBeVisible()
  },
}

export const AuditLog: Story = {
  beforeEach: asDeveloper,
  args: { path: "/admin/audit" },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByText("key: Moderator bot")).toBeVisible()
    await expect(canvas.getByText("Took down lobby")).toBeVisible()
  },
}
