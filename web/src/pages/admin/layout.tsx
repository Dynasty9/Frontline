import {
  ChartLineUpIcon,
  FilmStripIcon,
  GaugeIcon,
  KeyIcon,
  ListChecksIcon,
  PackageIcon,
  SwordIcon,
  UserCircleIcon,
  UsersThreeIcon,
  WarningIcon,
  WifiHighIcon,
} from "@phosphor-icons/react"
import { useQuery } from "@tanstack/react-query"
import { useState } from "react"
import { NavLink, Outlet } from "react-router"
import { SectionLabel } from "@/components/battles"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { usePageTitle } from "@/hooks/use-page-title"
import { openSignIn } from "@/hooks/use-sign-in-dialog"
import { useAccount } from "@/lib/account"
import { AdminError, fetchWho } from "@/lib/admin"
import { savedToken, saveToken } from "@/lib/reports"

const NAV: [string, string, React.ElementType][] = [
  ["/admin", "Overview", GaugeIcon],
  ["/admin/players", "Players", UsersThreeIcon],
  ["/admin/lobbies", "Lobbies", WifiHighIcon],
  ["/admin/battles", "Battles", SwordIcon],
  ["/admin/reports", "Reports", ChartLineUpIcon],
  ["/admin/errors", "Errors", WarningIcon],
  ["/admin/replays", "Broadcasts", FilmStripIcon],
  ["/admin/releases", "Releases", PackageIcon],
  ["/admin/keys", "API keys", KeyIcon],
  ["/admin/audit", "Audit log", ListChecksIcon],
]

/**
 * /admin: the developers' pages. Open to a signed-in account the database
 * lists as a developer, or to whoever pastes an admin API key or the reports
 * token (kept in this browser). The matchmaker checks every call itself; this
 * only decides what to show.
 */
export default function AdminLayout() {
  usePageTitle("Admin")
  const { user } = useAccount()
  const [token, setToken] = useState(savedToken)
  const reader = token ? `token:${token.slice(0, 12)}` : user ? `account:${user.id}` : null
  const who = useQuery({
    queryKey: ["admin", "who", reader],
    queryFn: fetchWho,
    enabled: reader !== null,
    retry: false,
    staleTime: 60_000,
  })
  const forget = () => {
    saveToken("")
    setToken("")
  }

  if (reader === null) return <Gate onToken={(t) => (saveToken(t), setToken(t))} />
  if (who.error) {
    const status = (who.error as AdminError).status
    return (
      <Gate
        onToken={(t) => (saveToken(t), setToken(t))}
        problem={
          status === 403
            ? token
              ? "That key or token isn't allowed in."
              : "That account is not a developer. Sign in with one, or paste an admin API key."
            : who.error.message
        }
        onForget={token ? forget : undefined}
      />
    )
  }
  if (!who.data) return <div className="min-h-[60vh]" aria-busy="true" />

  return (
    <div className="mx-auto max-w-7xl px-4 pt-12 pb-24 sm:px-6">
      <div className="flex flex-wrap items-baseline justify-between gap-4">
        <SectionLabel>Frontline / Admin</SectionLabel>
        <p className="font-mono text-xs text-muted-foreground uppercase">
          {who.data.via === "account" ? `Signed in as ${who.data.name}` : who.data.name}
          {who.data.scope === "read" && " · read only"}
          {token && (
            <button className="ml-3 underline-offset-2 hover:text-foreground hover:underline" onClick={forget}>
              Forget key
            </button>
          )}
        </p>
      </div>
      <div className="mt-6 grid gap-8 lg:grid-cols-[13rem_1fr]">
        <nav aria-label="Admin" className="lg:sticky lg:top-24 lg:self-start">
          <ul className="flex gap-1 overflow-x-auto pb-2 lg:flex-col lg:overflow-visible lg:pb-0">
            {NAV.map(([to, label, Icon]) => (
              <li key={to}>
                <NavLink
                  to={to}
                  end={to === "/admin"}
                  className={({ isActive }) =>
                    `flex items-center gap-2.5 border-l-2 px-3 py-2 text-sm whitespace-nowrap transition-colors ${
                      isActive
                        ? "border-primary bg-primary/10 text-foreground"
                        : "border-transparent text-muted-foreground hover:bg-muted/50 hover:text-foreground"
                    }`
                  }
                >
                  <Icon className="size-4" />
                  {label}
                </NavLink>
              </li>
            ))}
          </ul>
        </nav>
        <div className="min-w-0">
          <Outlet context={who.data} />
        </div>
      </div>
    </div>
  )
}

function Gate({
  onToken,
  problem,
  onForget,
}: {
  onToken: (t: string) => void
  problem?: string
  onForget?: () => void
}) {
  const [value, setValue] = useState("")
  return (
    <div className="mx-auto max-w-md px-4 pt-24 pb-32">
      <SectionLabel>Frontline / Admin</SectionLabel>
      <h1 className="mt-3 font-display text-4xl font-extrabold uppercase">Admin</h1>
      <p className="mt-4 text-sm text-muted-foreground">
        For the developers: players, lobbies, battles, crash and performance reports, keys. Sign in with a developer
        account, or paste an admin API key (it stays in this browser).
      </p>
      {problem && (
        <p role="alert" className="mt-4 text-sm text-destructive">
          {problem}
        </p>
      )}
      <form
        className="mt-6 flex gap-2"
        onSubmit={(e) => {
          e.preventDefault()
          if (value.trim()) onToken(value.trim())
        }}
      >
        <Input
          type="password"
          aria-label="Admin API key"
          value={value}
          onChange={(e) => setValue(e.target.value)}
          placeholder="fla_…"
        />
        <Button type="submit">Open</Button>
      </form>
      <div className="mt-4 flex gap-2">
        <Button variant="outline" onClick={openSignIn}>
          <UserCircleIcon />
          Sign in
        </Button>
        {onForget && (
          <Button variant="ghost" onClick={onForget}>
            Forget key
          </Button>
        )}
      </div>
    </div>
  )
}
