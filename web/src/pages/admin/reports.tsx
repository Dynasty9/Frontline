import { usePageTitle } from "@/hooks/use-page-title"
import { savedToken } from "@/lib/reports"
import { ReportsPanel } from "@/pages/reports"

/** /admin/reports: the crash and performance reports players' games send. */
export default function AdminReports() {
  usePageTitle("Reports · Admin")
  // with the key or token pasted into the admin pages, else as the signed-in developer
  return <ReportsPanel reader={savedToken() || null} />
}
