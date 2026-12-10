import { useOutletContext } from "react-router"
import type { Who } from "@/lib/admin"

/** Who is using the admin pages (their layout checked): a read-only key or token sees no buttons that change things. */
export const useWho = () => useOutletContext<Who>()
export const canWrite = (who: Who) => who.scope === "write"
