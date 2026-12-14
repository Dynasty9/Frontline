import "@fontsource/ibm-plex-mono/400.css"
import "@fontsource/ibm-plex-mono/500.css"
import { MotionConfig } from "motion/react"
import { usePageTitle } from "@/hooks/use-page-title"
import { latestRound, ROUNDS, type LabsRound } from "@/lib/labs"
import { Battles } from "@/components/labs/battles"
import { Figure, Forest, Matrix, RatingCaption } from "@/components/labs/figures"
import { Hero } from "@/components/labs/hero"
import { Leader } from "@/components/labs/leader"
import { minutes } from "@/components/labs/format"
import { Rise } from "@/components/labs/motion"
import { Protocol } from "@/components/labs/protocol"
import { Standings } from "@/components/labs/standings"

/**
 * /labs: Frontline Labs, the AI benchmark's report. Programs that language
 * models write command a side of an ordinary battle; every week each plays
 * every other, best of three, and this page reports the latest round the way
 * a lab reports a measurement: the result, how sure it is, and how it was got.
 */
export default function LabsPage({ rounds = ROUNDS }: { rounds?: LabsRound[] }) {
  usePageTitle("Frontline Labs")
  const round = latestRound(rounds)
  return (
    <MotionConfig reducedMotion="user">
      <div className="labs relative isolate overflow-x-clip">
        <Hero round={round} />
        <div className="mx-auto max-w-6xl px-4 pb-24 sm:px-6">
          {round ? <Report round={round} /> : <NoRound />}
          <Protocol round={round} />
        </div>
      </div>
    </MotionConfig>
  )
}

function NoRound() {
  return (
    <p className="mt-12 max-w-2xl text-lg text-cream/80">
      No round has been published yet. The first one appears here once the entries have played.
    </p>
  )
}

function Report({ round }: { round: LabsRound }) {
  const rows = round.rows
  return (
    <>
      {round.pilot && (
        <Rise>
          <aside className="flex gap-4 border-l-2 border-primary bg-primary/[0.06] py-3 pr-4 pl-4 text-sm leading-relaxed text-cream/80">
            <span className="labs-mono shrink-0 text-primary">Pilot</span>
            <p>
              These are {minutes(round.settings.timeLimit)} battles between the game&apos;s own AI and the baseline
              bots, run to calibrate the range. No model has entered yet. Ranked rounds are 30-minute battles played at
              the game&apos;s own pace.
            </p>
          </aside>
        </Rise>
      )}
      <Leader round={round} />
      <Figure n={2} title="Rating, with the range it most likely lies in" caption={<RatingCaption />}>
        <Forest rows={rows} />
      </Figure>
      <Figure
        n={3}
        title="Every pairing, game by game"
        caption="Each cell gives the row's games won, drawn and lost against the column, over their best of three. Warmer cells won more than they lost; point at one to follow its row and column."
      >
        <Matrix round={round} />
      </Figure>
      <Standings rows={rows} />
      <Battles round={round} />
    </>
  )
}
