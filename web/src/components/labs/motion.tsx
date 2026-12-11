// The Labs page's motion: the rise into view and the count-up.

import { animate, motion, useInView, useReducedMotion } from "motion/react"
import { type ReactNode, useEffect, useRef } from "react"
import { EASE } from "@/components/labs/format"

/** Rises into place the first time it scrolls into view. */
export function Rise({ children, className, delay = 0 }: { children: ReactNode; className?: string; delay?: number }) {
  return (
    <motion.div
      className={className}
      initial={{ opacity: 0, y: 28 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-60px" }}
      transition={{ duration: 0.8, ease: EASE, delay }}
    >
      {children}
    </motion.div>
  )
}

/** A number that counts up to its value once it comes into view. */
export function Count({
  to,
  from = 0,
  format = String,
}: {
  to: number
  from?: number
  format?: (v: number) => string
}) {
  const ref = useRef<HTMLSpanElement>(null)
  const inView = useInView(ref, { once: true })
  const reduce = useReducedMotion()
  useEffect(() => {
    const node = ref.current
    if (!inView || reduce || !node) return
    const controls = animate(from, to, {
      duration: 1.4,
      ease: EASE,
      onUpdate: (v) => (node.textContent = format(Math.round(v))),
    })
    return () => controls.stop()
  }, [inView, reduce, from, to, format])
  return (
    <span ref={ref} className="tabular-nums">
      {format(to)}
    </span>
  )
}
