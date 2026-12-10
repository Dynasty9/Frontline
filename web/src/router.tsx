import type { ComponentType } from "react"
import { Navigate, type RouteObject } from "react-router"
import Home from "@/pages/home"
import { Layout } from "@/pages/layout"
import NotFound from "@/pages/not-found"
import PageError from "@/pages/page-error"
import ReportsMoved from "@/pages/reports-moved"
import { withFreshBuild } from "@/lib/stale-build"

// The site's pages. The front page comes with the first load; the others are
// fetched when they're first visited, so the front page doesn't wait on them
// (and a tab left open across a deploy reloads onto the new build for them).
// Railway serves index.html for any address that isn't a file, and the
// router takes it from there.

const page = (load: () => Promise<{ default: ComponentType }>) => async () => ({
  Component: (await withFreshBuild(load)).default,
})

export const routes: RouteObject[] = [
  {
    path: "/",
    Component: Layout,
    // the first load of a page that's fetched on demand: just the page's colour while it comes
    HydrateFallback: () => null,
    children: [
      {
        // inside the layout, so a page that breaks keeps the header and footer
        ErrorBoundary: PageError,
        children: [
          { index: true, Component: Home },
          { path: "play", lazy: page(() => import("@/pages/play")) },
          { path: "watch/:id", lazy: page(() => import("@/pages/watch")) },
          { path: "battles", lazy: page(() => import("@/pages/battles")) },
          { path: "ranks", lazy: page(() => import("@/pages/ranks")) },
          { path: "manual", lazy: page(() => import("@/pages/manual")) },
          // one route with the entry optional, so moving between entries keeps the page (and its 3D viewer)
          { path: "manual/:section/:entry?", lazy: page(() => import("@/pages/manual-section")) },
          // the vehicle roster's old address: it's the manual's vehicles now
          { path: "vehicles", element: <Navigate to="/manual/vehicles" replace /> },
          { path: "leaderboards", lazy: page(() => import("@/pages/leaderboards")) },
          { path: "player/:callsign", lazy: page(() => import("@/pages/player")) },
          { path: "player/:callsign/battle/:id", lazy: page(() => import("@/pages/battle")) },
          { path: "profile", lazy: page(() => import("@/pages/profile")) },
          // the profile's old address
          { path: "account", element: <Navigate to="/profile" replace /> },
          { path: "changelog", lazy: page(() => import("@/pages/changelog")) },
          { path: "labs", lazy: page(() => import("@/pages/labs")) },
          // the developers' pages: players, lobbies, battles, reports, keys (the matchmaker checks every call)
          {
            path: "admin",
            lazy: page(() => import("@/pages/admin/layout")),
            children: [
              { index: true, lazy: page(() => import("@/pages/admin/overview")) },
              { path: "players", lazy: page(() => import("@/pages/admin/players")) },
              { path: "players/:id", lazy: page(() => import("@/pages/admin/player")) },
              { path: "lobbies", lazy: page(() => import("@/pages/admin/lobbies")) },
              { path: "battles", lazy: page(() => import("@/pages/admin/battles")) },
              { path: "battles/:id", lazy: page(() => import("@/pages/admin/battle")) },
              { path: "reports", lazy: page(() => import("@/pages/admin/reports")) },
              { path: "errors", lazy: page(() => import("@/pages/admin/errors")) },
              { path: "replays", lazy: page(() => import("@/pages/admin/replays")) },
              { path: "releases", lazy: page(() => import("@/pages/admin/releases")) },
              { path: "keys", lazy: page(() => import("@/pages/admin/keys")) },
              { path: "audit", lazy: page(() => import("@/pages/admin/audit")) },
            ],
          },
          // the reports' old address (a report's ?id= and all)
          { path: "reports", Component: ReportsMoved },
          { path: "*", Component: NotFound },
        ],
      },
    ],
  },
]
