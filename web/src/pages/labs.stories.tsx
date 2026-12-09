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

/** The latest published round (tools/arena/results/), as the site builds it in. */
export const LatestRound: Story = {
  beforeEach: mockMatchmaker({ health }),
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(await canvas.findByRole("heading", { level: 1, name: /best battlefield commander/ })).toBeVisible()
    const round = latestRound()
    if (!round) return
    await expect(canvas.getByRole("heading", { level: 2, name: round.rows[0].name })).toBeVisible()
    await expect(canvas.getByRole("heading", { level: 2, name: "Methods" })).toBeVisible()
  },
}
