import { useQuery } from "@tanstack/react-query"

// The packs the model stage is started with: the explosions a sortie's bombs go
// off with. The rest of the game's pictures stay on the server until a battle.
export const STAGE_PACKS = ["vfx"]

/**
 * Whether the game's browser build is on this site with the Field Manual's
 * model stage in it (/game/viewer.json says `manual: 4`): null while that's
 * being checked, with what the stage downloads the first time: the game, and
 * the packs of its pictures the stage asks for (a battle fetches them all). Without it, the manual
 * still shows every entry's details.
 */
export function useViewer() {
  const viewer = useQuery({
    queryKey: ["viewer-build"],
    queryFn: async ({ signal }) => {
      const response = await fetch("/game/viewer.json", { signal })
      return response.ok
        ? (response.json() as Promise<{ manual?: number; bytes?: number; packs?: Record<string, number> }>)
        : null
    },
    retry: false,
    staleTime: Infinity,
  })
  return {
    available: viewer.isPending ? null : viewer.data?.manual === 4,
    /** what a first visit to a model downloads, compressed (newer manifests say) */
    bytes:
      typeof viewer.data?.bytes === "number"
        ? viewer.data.bytes + STAGE_PACKS.reduce((sum, pack) => sum + (viewer.data?.packs?.[pack] ?? 0), 0)
        : undefined,
  }
}
