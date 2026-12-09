import { useQuery } from "@tanstack/react-query"
import { useState } from "react"
import { AdminHeading, AdminTable, Loading, Td, Th } from "@/components/admin-kit"
import { Badge } from "@/components/ui/badge"
import { usePageTitle } from "@/hooks/use-page-title"
import { type ErrorEntry, fetchErrors, when } from "@/lib/admin"

const top = (counts: Record<string, number>, n = 3) =>
  Object.entries(counts)
    .toSorted((a, b) => b[1] - a[1])
    .slice(0, n)
    .map(([k, v]) => `${k || "?"} ×${v}`)
    .join(", ")

/** /admin/errors: every distinct error players' games reported since the matchmaker started, the most common first. */
export default function AdminErrors() {
  usePageTitle("Errors · Admin")
  const q = useQuery({ queryKey: ["admin", "errors"], queryFn: fetchErrors, refetchInterval: 30_000 })
  const [open, setOpen] = useState<string | null>(null)
  return (
    <>
      <AdminHeading title="Errors">
        {q.data && (
          <p className="font-mono text-xs text-muted-foreground">
            {q.data.received.toLocaleString()} reports since the matchmaker started
          </p>
        )}
      </AdminHeading>
      <p className="mt-3 max-w-2xl text-sm text-muted-foreground">
        A running tally kept in the matchmaker&apos;s memory: it starts again at each deploy. Crashes are also kept
        whole under Reports.
      </p>
      <Loading what="errors" error={q.error} empty={q.data?.errors.length === 0} />
      {!!q.data?.errors.length && (
        <div className="mt-6">
          <AdminTable
            head={
              <>
                <Th right>Times</Th>
                <Th>Error</Th>
                <Th right>Sessions</Th>
                <Th>Versions</Th>
                <Th>Last seen</Th>
              </>
            }
          >
            {q.data.errors.map((e) => (
              <ErrorRow key={e.id} e={e} open={open === e.id} onToggle={() => setOpen(open === e.id ? null : e.id)} />
            ))}
          </AdminTable>
        </div>
      )}
    </>
  )
}

function ErrorRow({ e, open, onToggle }: { e: ErrorEntry; open: boolean; onToggle: () => void }) {
  return (
    <>
      <tr className="cursor-pointer hover:bg-muted/40" onClick={onToggle}>
        <Td right mono>
          {e.count.toLocaleString()}
        </Td>
        <Td>
          <div className="flex items-center gap-2">
            <Badge variant={e.kind === "crash" ? "destructive" : "outline"}>{e.kind}</Badge>
            <button className="line-clamp-1 text-left hover:text-primary" aria-expanded={open}>
              {e.message || e.where}
            </button>
          </div>
          {e.where && <div className="mt-0.5 line-clamp-1 font-mono text-xs text-muted-foreground">{e.where}</div>}
        </Td>
        <Td right mono>
          {e.sessions}
        </Td>
        <Td mono>{top(e.versions)}</Td>
        <Td mono>{when(e.last)}</Td>
      </tr>
      {open && (
        <tr>
          <td colSpan={5} className="bg-muted/30 p-3 text-xs">
            <p>
              <span className="text-muted-foreground">First seen</span> {when(e.first)} ·{" "}
              <span className="text-muted-foreground">OS</span> {top(e.os)} ·{" "}
              <span className="text-muted-foreground">GPU</span> {top(e.gpus)} ·{" "}
              <span className="text-muted-foreground">Driver</span> {top(e.drivers)}
              {e.context ? ` · in the ${e.context}` : ""}
            </p>
            {!!e.backtrace?.length && (
              <pre tabIndex={0} className="mt-2 overflow-x-auto font-mono">
                {e.backtrace.join("\n")}
              </pre>
            )}
          </td>
        </tr>
      )}
    </>
  )
}
