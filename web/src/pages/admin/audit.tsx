import { useInfiniteQuery } from "@tanstack/react-query"
import { AdminHeading, AdminTable, Loading, Td, Th } from "@/components/admin-kit"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { usePageTitle } from "@/hooks/use-page-title"
import { ACTIONS, fetchAudit, when } from "@/lib/admin"

const VIA = { account: "Website", key: "API key", token: "Token" } as const

/** /admin/audit: every change made through the admin area, newest first, by whom. */
export default function AdminAudit() {
  usePageTitle("Audit log · Admin")
  const q = useInfiniteQuery({
    queryKey: ["admin", "audit", "all"],
    queryFn: ({ pageParam }) => fetchAudit(pageParam),
    initialPageParam: "",
    getNextPageParam: (last) => (last.entries.length === 100 ? last.entries.at(-1)?.at : undefined),
  })
  const entries = q.data?.pages.flatMap((p) => p.entries) ?? []
  return (
    <>
      <AdminHeading title="Audit log" />
      <p className="mt-3 max-w-2xl text-sm text-muted-foreground">
        Every change made here or through the admin API: who made it, how they came in, and what they changed.
      </p>
      <Loading what="changes" error={q.error} empty={q.isSuccess && entries.length === 0} />
      {entries.length > 0 && (
        <div className="mt-6">
          <AdminTable
            head={
              <>
                <Th>When</Th>
                <Th>Who</Th>
                <Th>Did</Th>
                <Th>To</Th>
                <Th>Detail</Th>
              </>
            }
          >
            {entries.map((e) => (
              <tr key={e.id}>
                <Td mono>{when(e.at)}</Td>
                <Td>
                  {e.actor} <Badge variant="outline">{VIA[e.via]}</Badge>
                </Td>
                <Td>{ACTIONS[e.action] ?? e.action}</Td>
                <Td>{e.target}</Td>
                <Td mono>
                  {Object.entries(e.detail ?? {})
                    .filter(([, v]) => v !== null && v !== "")
                    .map(
                      ([k, v]) => `${k.replace(/_/g, " ")}: ${typeof v === "object" ? JSON.stringify(v) : String(v)}`
                    )
                    .join(" · ")}
                </Td>
              </tr>
            ))}
          </AdminTable>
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
          Older
        </Button>
      )}
    </>
  )
}
