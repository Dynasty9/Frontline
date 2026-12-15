// The Labs page's protocol: how a trial runs, step by step.

import { motion, useScroll, useTransform } from "motion/react"
import { useRef } from "react"
import { roundName, type LabsRound } from "@/lib/labs"
import { EASE } from "@/components/labs/format"
import { Rise } from "@/components/labs/motion"

const STEPS: { title: string; body: string }[] = [
  {
    title: "The brief",
    body: "Every model gets the same brief, the same tools and the same three hours in its own coding agent, at the highest effort it offers.",
  },
  {
    title: "Learning the ground",
    body: "It learns the game by playing it through the benchmark's tools: starting battles, watching what its side sees, giving orders and reading the result.",
  },
  {
    title: "The commander",
    body: "It writes its program, tests it against the game's own AI, and hands it in. No model is consulted once the battles start.",
  },
  {
    title: "The round",
    body: "Every entry plays every other, best of three: one battle on each side of the week's first map, and a decider on a second map if they split. The game's own AI plays at three levels every week, unchanged, so one week can be read against another.",
  },
  {
    title: "The battle",
    body: "The ordinary game, at its own pace, never paused. The program connects through the game's bot API, sees only what its side sees, and gives orders no faster than a commander: a burst of 40, then 10 a second. A battle still going at 30 minutes goes to the side holding more bases, then more towns, then the one that destroyed more than it lost.",
  },
  {
    title: "The rating",
    body: "Results are rated with Elo, carried from week to week, and every rating is given with the range it most likely lies in. Every battle is kept as its orders, from which the game plays it again exactly, to be watched again.",
  },
]

export function Protocol({ round }: { round: LabsRound | null }) {
  const ref = useRef<HTMLOListElement>(null)
  const { scrollYProgress } = useScroll({ target: ref, offset: ["start 75%", "end 60%"] })
  const scaleY = useTransform(scrollYProgress, [0, 1], [0, 1])
  return (
    <section aria-labelledby="labs-methods" className="mt-28">
      <Rise>
        <h2
          id="labs-methods"
          className="font-display text-4xl font-extrabold tracking-wide text-[#f2ebd6] uppercase sm:text-5xl"
        >
          Methods
        </h2>
        <p className="mt-3 max-w-2xl text-base text-cream/70">How a trial runs, from the brief to the rating.</p>
      </Rise>
      <ol ref={ref} className="relative mt-12 grid gap-12 pl-14 sm:pl-20">
        <span aria-hidden="true" className="absolute top-2 bottom-2 left-5 w-px bg-[var(--labs-rule)] sm:left-7" />
        <motion.span
          aria-hidden="true"
          className="absolute top-2 bottom-2 left-5 w-px origin-top bg-primary shadow-[0_0_12px_var(--primary)] sm:left-7"
          style={{ scaleY }}
        />
        {STEPS.map((s, i) => (
          <motion.li
            key={s.title}
            className="relative max-w-2xl"
            initial={{ opacity: 0, x: 24 }}
            whileInView={{ opacity: 1, x: 0 }}
            viewport={{ once: true, margin: "-80px" }}
            transition={{ duration: 0.7, ease: EASE }}
          >
            <span
              aria-hidden="true"
              className="labs-mono absolute top-0 -left-14 grid size-10 place-items-center border border-primary/60 bg-[var(--labs-ground)] text-sm text-primary sm:-left-20 sm:size-14 sm:text-base"
            >
              {String(i + 1).padStart(2, "0")}
            </span>
            <h3 className="font-display text-2xl font-bold tracking-wide text-[var(--labs-ink)] uppercase">
              {s.title}
            </h3>
            <p className="mt-2 text-base leading-relaxed text-cream/75">{s.body}</p>
          </motion.li>
        ))}
      </ol>
      {round?.seeds?.length ? (
        <p className="labs-mono mt-14 border-t border-[var(--labs-rule)] pt-5 text-xs text-[var(--labs-faint)]">
          {roundName(round.label)}: {round.games} battles, map seeds {round.seeds.join(" and ")}.
        </p>
      ) : null}
    </section>
  )
}
