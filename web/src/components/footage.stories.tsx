import type { Meta, StoryObj } from "@storybook/react-vite"
import { expect, waitFor, within } from "storybook/test"
import { Clip } from "@/components/footage"

// A clip from public/media in its HUD frame; it plays while it's on screen.
const meta = {
  title: "Site/Footage clip",
  component: Clip,
  args: { name: "fires", label: "Cam 05 · Fire mission", grid: "G4", className: "aspect-video w-[640px]" },
} satisfies Meta<typeof Clip>

export default meta
type Story = StoryObj<typeof meta>

export const FireMission: Story = {
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(canvas.getByText("Cam 05 · Fire mission")).toBeVisible()
    await expect(canvas.getByText("Grid G4")).toBeVisible()
  },
}

/** No map square: just the camera's caption and the timecode. */
export const WithoutGrid: Story = {
  args: { name: "sea", label: "Cam 06 · Naval", grid: undefined },
}

/** A strip of the next clip can show its poster before there's enough room to watch it. */
export const ScrollIntoView: Story = {
  render: (args) => (
    // oxlint-disable-next-line jsx-a11y/no-noninteractive-tabindex -- Keyboard users scroll this region with the arrow keys.
    <section aria-label="Scrollable footage" tabIndex={0} className="size-48 overflow-auto">
      <div className="pt-[1000px] pb-[300px]">
        <Clip {...args} className="size-48" />
      </div>
    </section>
  ),
  play: async ({ canvasElement }) => {
    const frame = within(canvasElement).getByRole("region", { name: "Scrollable footage" })
    const video = frame.querySelector("video")!
    await expect(video).not.toHaveAttribute("src")
    // Ten pixels of a 192px clip: the poster can load but the footage should wait.
    frame.scrollTop = 1000 - frame.clientHeight + 10
    await waitFor(() => expect(video).toHaveAttribute("poster", "/media/fires.jpg"))
    await expect(video).not.toHaveAttribute("src")
    frame.scrollTop = 1000
    await waitFor(() => expect(video).toHaveAttribute("src", "/media/fires.mp4"))
    frame.scrollTop = 0
    await waitFor(() => expect(video.paused).toBe(true))
    await expect(video).toHaveAttribute("src", "/media/fires.mp4")
  },
}
