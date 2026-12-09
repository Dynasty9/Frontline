import type { Meta, StoryObj } from "@storybook/react-vite"
import { expect, fn, screen, userEvent, waitFor } from "storybook/test"
import { ReelDialog } from "@/components/reel-dialog"

// The reel, with sound, over the page; the dialog renders outside the story's
// canvas (a portal), so the play function looks for it on the whole screen.
const meta = {
  title: "Site/Reel dialog",
  component: ReelDialog,
  args: { open: true, onClose: fn() },
} satisfies Meta<typeof ReelDialog>

export default meta
type Story = StoryObj<typeof meta>

export const Open: Story = {
  play: async ({ args }) => {
    // it fades in: keep looking until it has
    await waitFor(() => expect(screen.getByRole("dialog", { name: "Frontline gameplay footage" })).toBeVisible())
    await userEvent.click(screen.getByRole("button", { name: "Vehicle roll call" }))
    await expect(screen.getByLabelText("Vehicle roll call", { selector: "video" })).toHaveAttribute(
      "src",
      "/media/vehicles.mp4"
    )
    await expect(screen.getByLabelText("Vehicle roll call", { selector: "video" })).toHaveProperty("loop", true)
    await userEvent.click(screen.getByRole("button", { name: "Light and weather" }))
    await expect(screen.getByLabelText("Light and weather", { selector: "video" })).toHaveAttribute(
      "src",
      "/media/look.mp4"
    )
    await expect(screen.getByLabelText("Light and weather", { selector: "video" })).toHaveProperty("muted", true)
    await userEvent.click(screen.getByRole("button", { name: "Battle highlights" }))
    await expect(screen.getByLabelText("Battle highlights", { selector: "video" })).toHaveAttribute(
      "src",
      "/media/reel.mp4"
    )
    await userEvent.click(screen.getByRole("button", { name: "Close" }))
    await expect(args.onClose).toHaveBeenCalledOnce()
  },
}
