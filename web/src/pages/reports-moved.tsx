import { Navigate, useLocation } from "react-router"

/** /reports, where the crash and performance reports used to be: on to the admin pages, a report's ?id= and all. */
export default function ReportsMoved() {
  const { search } = useLocation()
  return <Navigate to={`/admin/reports${search}`} replace />
}
