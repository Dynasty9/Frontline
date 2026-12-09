import { CheckIcon, CopyIcon } from "@phosphor-icons/react"
import { useQuery, useQueryClient } from "@tanstack/react-query"
import { useState } from "react"
import { AdminHeading, AdminTable, Confirm, Loading, Panel, Td, Th } from "@/components/admin-kit"
import { useWho } from "@/hooks/use-who"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { Input } from "@/components/ui/input"
import { Label } from "@/components/ui/label"
import { usePageTitle } from "@/hooks/use-page-title"
import { type ApiKey, createKey, fetchKeys, MCP_URL, revokeKey, when } from "@/lib/admin"
import { MATCHMAKER_URL } from "@/lib/config"

/**
 * /admin/keys: API keys for scripts and agents. A key is shown once, when
 * it's made; the matchmaker keeps only a hash. "Read" keys read everything
 * here; "write" keys may also suspend, ban and take down. Only a developer
 * signed in here makes or revokes them.
 */
export default function AdminKeys() {
  usePageTitle("API keys · Admin")
  const who = useWho()
  const client = useQueryClient()
  const keys = useQuery({ queryKey: ["admin", "keys"], queryFn: fetchKeys, enabled: who.via === "account" })
  const [made, setMade] = useState<string | null>(null)
  return (
    <>
      <AdminHeading title="API keys" />
      <p className="mt-3 max-w-2xl text-sm text-muted-foreground">
        For agents and scripts that read the crash and performance reports, battles, players and lobbies. A key is shown
        once: copy it then. Revoke it here the moment it isn&apos;t needed.
      </p>
      {who.via !== "account" ? (
        <p className="mt-6 text-muted-foreground">Keys are made and revoked by a developer signed in on this site.</p>
      ) : (
        <>
          <NewKey
            onMade={async (key) => {
              setMade(key)
              await client.invalidateQueries({ queryKey: ["admin", "keys"] })
            }}
          />
          {made && <MadeKey value={made} onDone={() => setMade(null)} />}
          <Panel title="Keys">
            <Loading what="keys" error={keys.error} empty={keys.data?.length === 0} />
            {!!keys.data?.length && (
              <AdminTable
                head={
                  <>
                    <Th>Name</Th>
                    <Th>Key</Th>
                    <Th>Can</Th>
                    <Th>Made</Th>
                    <Th>Last used</Th>
                    <Th />
                  </>
                }
              >
                {keys.data.map((k) => (
                  <KeyRow key={k.id} k={k} onRevoked={() => client.invalidateQueries({ queryKey: ["admin"] })} />
                ))}
              </AdminTable>
            )}
          </Panel>
        </>
      )}
      <Connect example={made ?? "fla_…"} />
    </>
  )
}

function NewKey({ onMade }: { onMade: (key: string) => Promise<void> }) {
  const [name, setName] = useState("")
  const [scope, setScope] = useState<"read" | "write">("read")
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState("")
  return (
    <form
      className="mt-6 flex flex-wrap items-end gap-3"
      onSubmit={(e) => {
        e.preventDefault()
        setBusy(true)
        setError("")
        createKey(name.trim(), scope)
          .then((r) => onMade(r.key))
          .then(
            () => (setName(""), setBusy(false)),
            (err: Error) => (setError(err.message), setBusy(false))
          )
      }}
    >
      <div className="grid gap-1.5">
        <Label htmlFor="key-name">Name</Label>
        <Input
          id="key-name"
          className="w-64"
          value={name}
          maxLength={60}
          placeholder="What will use it, e.g. Crash triage agent"
          onChange={(e) => setName(e.target.value)}
        />
      </div>
      <fieldset className="flex gap-1">
        <legend className="sr-only">What it may do</legend>
        {(["read", "write"] as const).map((s) => (
          <Button
            key={s}
            type="button"
            variant={scope === s ? "default" : "outline"}
            aria-pressed={scope === s}
            onClick={() => setScope(s)}
          >
            {s === "read" ? "Read only" : "Read and act"}
          </Button>
        ))}
      </fieldset>
      <Button type="submit" disabled={busy || !name.trim()}>
        Make a key
      </Button>
      {error && (
        <p role="alert" className="w-full text-sm text-destructive">
          {error}
        </p>
      )}
    </form>
  )
}

function Copy({ text, label }: { text: string; label: string }) {
  const [done, setDone] = useState(false)
  return (
    <Button
      size="sm"
      variant="outline"
      onClick={() => {
        void navigator.clipboard?.writeText(text).then(() => {
          setDone(true)
          window.setTimeout(() => setDone(false), 1500)
        })
      }}
    >
      {done ? <CheckIcon /> : <CopyIcon />}
      {done ? "Copied" : label}
    </Button>
  )
}

function MadeKey({ value, onDone }: { value: string; onDone: () => void }) {
  return (
    <output className="mt-6 block border border-primary/50 bg-primary/5 p-4">
      <p className="text-sm font-semibold">Your new key. It won&apos;t be shown again.</p>
      <div className="mt-3 flex flex-wrap items-center gap-2">
        <code className="bg-background px-2 py-1.5 font-mono text-xs break-all">{value}</code>
        <Copy text={value} label="Copy key" />
        <Button size="sm" variant="ghost" onClick={onDone}>
          I&apos;ve saved it
        </Button>
      </div>
    </output>
  )
}

function KeyRow({ k, onRevoked }: { k: ApiKey; onRevoked: () => Promise<unknown> }) {
  return (
    <tr className={k.revoked_at ? "text-muted-foreground" : ""}>
      <Td>{k.name}</Td>
      <Td mono>{k.prefix}…</Td>
      <Td>
        <Badge variant={k.scope === "write" ? "default" : "outline"}>
          {k.scope === "write" ? "Read and act" : "Read"}
        </Badge>
      </Td>
      <Td mono>{when(k.created_at)}</Td>
      <Td mono>{k.last_used_at ? when(k.last_used_at) : "Never"}</Td>
      <Td right>
        {k.revoked_at ? (
          <span className="text-xs">Revoked {when(k.revoked_at)}</span>
        ) : (
          <Confirm
            size="xs"
            destructive
            label="Revoke…"
            title={`Revoke "${k.name}"?`}
            description="Anything using it is turned away from its next request. This can't be undone: make a new key instead."
            confirm="Revoke"
            run={async () => {
              await revokeKey(k.id)
              await onRevoked()
            }}
          />
        )}
      </Td>
    </tr>
  )
}

/** How an agent or a script connects: the MCP server, or the routes themselves. */
function Connect({ example }: { example: string }) {
  const config = JSON.stringify(
    { mcpServers: { frontline: { type: "http", url: MCP_URL, headers: { Authorization: `Bearer ${example}` } } } },
    null,
    2
  )
  const curl = `curl -H "Authorization: Bearer ${example}" "${MATCHMAKER_URL}/admin/battles?limit=5"`
  return (
    <Panel title="Connecting an agent">
      <div className="grid gap-6 text-sm lg:grid-cols-2">
        <div>
          <h3 className="font-semibold">As an MCP server</h3>
          <p className="mt-1 text-muted-foreground">
            The matchmaker serves MCP over HTTP at <code className="font-mono text-xs">{MCP_URL}</code>, with read-only
            tools: overview, list_reports, get_report, error_tally, list_battles, get_battle, list_players, get_player,
            list_lobbies, list_replays and audit_log. Give the key as a bearer token. In an MCP client&apos;s JSON
            settings:
          </p>
          <pre tabIndex={0} className="mt-3 overflow-x-auto bg-muted/40 p-3 font-mono text-xs">
            {config}
          </pre>
          <div className="mt-2">
            <Copy text={config} label="Copy settings" />
          </div>
        </div>
        <div>
          <h3 className="font-semibold">Over HTTP</h3>
          <p className="mt-1 text-muted-foreground">
            Every admin page reads a route under <code className="font-mono text-xs">/admin/</code> that takes the same
            key: overview, players, battles, lobbies, ip-bans, replays, errors, audit, and the reports at{" "}
            <code className="font-mono text-xs">/reports</code>. Read-and-act keys may also PATCH players and DELETE
            lobbies.
          </p>
          <pre tabIndex={0} className="mt-3 overflow-x-auto bg-muted/40 p-3 font-mono text-xs whitespace-pre-wrap">
            {curl}
          </pre>
          <div className="mt-2">
            <Copy text={curl} label="Copy" />
          </div>
        </div>
      </div>
    </Panel>
  )
}
