import { useEffect } from "react"
import { useInView } from "@/hooks/use-in-view"
import { useReducedMotion } from "@/hooks/use-reduced-motion"
import { media, saveData } from "@/lib/media"

/** Show a still as footage approaches. Keep a clip buffered when scrolling away so it can resume. */
export function useBackgroundFootage(name: string, inView: boolean, { still = false, eagerPoster = false } = {}) {
  const [ref, near] = useInView<HTMLVideoElement>({ once: true, margin: "600px 0px" })
  const reduced = useReducedMotion()
  const allowed = !still && !reduced && !saveData()
  const src = media(name, "mp4")

  useEffect(() => {
    const video = ref.current
    if (!video) return
    if (allowed && inView) {
      if (video.getAttribute("src") !== src) video.src = src
      video.play().catch(() => {})
    } else {
      video.pause()
      if (video.hasAttribute("src") && (!allowed || video.getAttribute("src") !== src)) {
        video.removeAttribute("src")
        video.load()
      }
    }
  }, [allowed, inView, ref, src])

  return {
    ref,
    poster: eagerPoster || near ? media(name, "jpg") : undefined,
    loop: true,
    playsInline: true,
    preload: "none" as const,
    "aria-hidden": true,
  }
}
