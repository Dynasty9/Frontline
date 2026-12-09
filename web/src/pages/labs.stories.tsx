import type { Meta, StoryObj } from "@storybook/react-vite"
import { expect, within } from "storybook/test"
import { latestRound } from "@/lib/labs"
import { health } from "@/test/fixtures"
import { mockMatchmaker } from "@/test/network"
import { loadPage } from "@/test/load-page"
import { SiteAt } from "@/test/router"

const meta = {
  title: "Pages/Labs",
  component: SiteAt,
  parameters: { layout: "fullscreen", router: false },
  loaders: [loadPage],
  args: { path: "/labs" },
} satisfies Meta<typeof SiteAt>
export default meta
type Story = StoryObj<typeof meta>

const wait = (ms: number) => new Promise((done) => setTimeout(done, ms))

/** The latest published round (tools/arena/results/), as the site builds it in. */
export const LatestRound: Story = {
  beforeEach: mockMatchmaker({ health }),
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(
      await canvas.findByRole("heading", { level: 1, name: /AI commanders, tested in battle/ })
    ).toBeVisible()
    const round = latestRound()
    if (!round) return
    // (further down the page, they rise into view as it scrolls)
    await expect(canvas.getByRole("heading", { level: 2, name: round.rows[0].name })).toBeInTheDocument()
    await expect(canvas.getByRole("heading", { level: 2, name: "Methods" })).toBeInTheDocument()
    // scroll down the page so every part rises into view, and let those animations finish, so the
    // accessibility check reads the colours as they settle
    for (const part of canvasElement.querySelectorAll("section, figure, ol")) {
      part.scrollIntoView({ block: "center" })
      await wait(250)
    }
    await wait(2500)
  },
}
