import { ArrowSquareOutIcon } from "@phosphor-icons/react"
import { useQuery } from "@tanstack/react-query"
import { AdminHeading, AdminTable, Loading, Panel, Stat, Td, Th } from "@/components/admin-kit"
import { Badge } from "@/components/ui/badge"
import { Button } from "@/components/ui/button"
import { usePageTitle } from "@/hooks/use-page-title"
import { fetchOverview, when } from "@/lib/admin"
import { GITHUB_REPO, GITHUB_URL } from "@/lib/config"
import { latest } from "@/lib/releases"

type GitHubRelease = {
  id: number
  tag_name: string
  name: string
  html_url: string
  published_at: string
  draft: boolean
  prerelease: boolean
  assets: { name: string; download_count: number; size: number }[]
}

// GitHub's own list, with each download's count (public: no key needed)
const fetchGitHubReleases = async (): Promise<GitHubRelease[]> => {
  const res = await fetch(`https://api.github.com/repos/${GITHUB_REPO}/releases?per_page=12`, {
    headers: { Accept: "application/vnd.github+json" },
  })
  if (!res.ok) throw new Error(`GitHub answered ${res.status}.`)
  return (await res.json()) as GitHubRelease[]
}

const downloads = (r: GitHubRelease) => r.assets.reduce((n, a) => n + a.download_count, 0)

/**
 * /admin/releases: which version the website and the matchmaker were deployed
 * with, every release's downloads, and where to make the next one (a release
 * is the Release workflow's button, then merging the pull request it opens).
 */
export default function AdminReleases() {
  usePageTitle("Releases · Admin")
  const o = useQuery({ queryKey: ["admin", "overview"], queryFn: fetchOverview })
  const gh = useQuery({ queryKey: ["github", "releases"], queryFn: fetchGitHubReleases, staleTime: 5 * 60_000 })
  const served = o.data?.release?.version
  return (
    <>
      <AdminHeading title="Releases">
        <div className="flex flex-wrap gap-2">
          <Button asChild size="sm">
            <a href={`${GITHUB_URL}/actions/workflows/release.yml`} target="_blank" rel="noreferrer">
              Start a release <ArrowSquareOutIcon />
            </a>
          </Button>
          <Button asChild size="sm" variant="outline">
            <a href={`${GITHUB_URL}/tree/main/changelog/unreleased`} target="_blank" rel="noreferrer">
              What&apos;s waiting <ArrowSquareOutIcon />
            </a>
          </Button>
        </div>
      </AdminHeading>
      <dl className="mt-8 grid grid-cols-2 gap-6 sm:grid-cols-4">
        <Stat label="Website offers" value={`v${latest.version}`} hint={when(latest.published)} />
        <Stat
          label="Game updater offers"
          value={served ? `v${served}` : "-"}
          hint={
            served && served !== latest.version
              ? "Not the same as the website: a deploy is behind"
              : "From the matchmaker"
          }
        />
        <Stat label="Downloads, latest" value={gh.data?.[0] ? downloads(gh.data[0]).toLocaleString() : "-"} />
        <Stat
          label="Downloads, last 12"
          value={gh.data ? gh.data.reduce((n, r) => n + downloads(r), 0).toLocaleString() : "-"}
        />
      </dl>
      <p className="mt-6 max-w-2xl text-sm text-muted-foreground">
        A release is one press and one merge: Start a release runs the Release workflow, which builds everything merged
        since the last one and opens its pull request; merging that publishes it. A daily run does both when changelog
        entries are waiting.
      </p>
      <Panel title="On GitHub">
        <Loading what="releases" error={gh.error} empty={gh.data?.length === 0} />
        {!!gh.data?.length && (
          <AdminTable
            head={
              <>
                <Th>Version</Th>
                <Th>Published</Th>
                <Th right>Downloads</Th>
                <Th>Most downloaded</Th>
              </>
            }
          >
            {gh.data.map((r) => {
              const best = r.assets.toSorted((a, b) => b.download_count - a.download_count)[0]
              return (
                <tr key={r.id}>
                  <Td>
                    <a href={r.html_url} target="_blank" rel="noreferrer" className="font-medium hover:text-primary">
                      {r.name || r.tag_name}
                    </a>{" "}
                    {r.draft && <Badge variant="secondary">Draft</Badge>}
                    {r.prerelease && <Badge variant="outline">Pre-release</Badge>}
                  </Td>
                  <Td mono>{when(r.published_at)}</Td>
                  <Td right mono>
                    {downloads(r).toLocaleString()}
                  </Td>
                  <Td mono>{best ? `${best.name} ×${best.download_count}` : "-"}</Td>
                </tr>
              )
            })}
          </AdminTable>
        )}
      </Panel>
    </>
  )
}
