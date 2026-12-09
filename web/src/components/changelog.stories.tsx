import type { Meta, StoryObj } from "@storybook/react-vite"
import { expect, fireEvent, screen, userEvent, waitFor, within } from "storybook/test"
import { KindBadge, ReleaseCard, WhatsNew } from "@/components/changelog"
import { releases } from "@/lib/changelog"
import { release } from "@/test/fixtures"
import gif from "@/test/animation.gif"
import webm from "@/test/animation.webm"

const meta = {
  title: "Site/Changelog",
  component: ReleaseCard,
  args: { release, latest: true },
  // browsing writes the picture being looked at into the address: each story starts without the last one's
  beforeEach: () =>
    window.history.replaceState(window.history.state, "", window.location.pathname + window.location.search),
} satisfies Meta<typeof ReleaseCard>

export default meta
type Story = StoryObj<typeof meta>

/** One release, its changes grouped new, improved, fixed. Click a picture to see it full size. */
export const Release: Story = {
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(canvas.getByRole("heading", { name: release.name })).toBeVisible()
    await userEvent.click(canvasElement.querySelector("summary")!)
    const [first] = release.entries[0].screenshots
    await userEvent.click(canvas.getByRole("button", { name: `Enlarge: ${first.caption}` }))
    // the dialog is portalled to the end of <body>, outside the story's canvas
    const dialog = await waitFor(() => screen.getByRole("dialog"))
    // it fades in: keep looking until it has (checked at once, it can still be at opacity 0)
    await waitFor(() => expect(within(dialog).getByRole("img", { name: first.caption })).toBeVisible())
    await userEvent.keyboard("{Escape}")
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull())
  },
}

export const OlderRelease: Story = {
  args: { latest: false },
}

const painted = () => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve)))

export const WithVideo: Story = {
  args: {
    release: {
      ...release,
      entries: [
        {
          ...release.entries[0],
          videos: [{ url: "/media/fires.mp4", poster: "/media/fires.jpg", caption: "Fire spreads across the grass." }],
        },
      ],
    },
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await userEvent.click(canvasElement.querySelector("summary")!)
    const video = canvas.getByLabelText("Fire spreads across the grass.") as HTMLVideoElement
    await expect(video).toBeVisible()
    await expect(video).toHaveAttribute("controls")
    await expect(video).toHaveAttribute("preload", "none")
    await expect(video).toHaveAttribute("poster", "/media/fires.jpg")
    await expect(video).not.toHaveAttribute("autoplay")
    await expect(video.muted).toBe(true)
    await expect(video.loop).toBe(true)
    video.scrollIntoView()
    await waitFor(() => expect(video.currentTime).toBeGreaterThan(0), { timeout: 5000 })
    // Move it fully off screen so leaving the viewport stops playback.
    video.style.transform = "translateY(200vh)"
    await waitFor(() => expect(video.paused).toBe(true))
    video.style.transform = ""
    video.scrollIntoView()
    await waitFor(() => expect(video.paused).toBe(false))
    video.pause()
    await waitFor(() => expect(video.paused).toBe(true))
    // Let native media and intersection events settle, without mocking either.
    await painted()
    video.style.transform = "translateY(200vh)"
    await painted()
    video.style.transform = ""
    video.scrollIntoView()
    await painted()
    await expect(video.paused).toBe(true)
    // oxlint-disable-next-line storybook/context-in-play-function -- Native HTML video playback, not another story.
    await video.play()
    await waitFor(() => expect(video.paused).toBe(false))
    video.style.transform = "translateY(200vh)"
    await waitFor(() => expect(video.paused).toBe(true))
    video.style.transform = ""
    video.scrollIntoView()
    await waitFor(() => expect(video.paused).toBe(false))
  },
}

export const WithWebM: Story = {
  ...WithVideo,
  args: {
    release: {
      ...release,
      entries: [
        {
          ...release.entries[0],
          videos: [{ url: webm, poster: "/media/fires.jpg", caption: "Fire spreads across the grass." }],
        },
      ],
    },
  },
}

export const WithGif: Story = {
  args: {
    release: {
      ...release,
      entries: [
        { ...release.entries[0], videos: [{ url: gif, poster: "/media/fires.jpg", caption: "Animated GIF example." }] },
      ],
    },
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await userEvent.click(canvasElement.querySelector("summary")!)
    const img = canvas.getByRole("img", { name: "Animated GIF example." }) as HTMLImageElement
    img.scrollIntoView()
    await waitFor(() => expect(img).toHaveAttribute("src", gif))
    await waitFor(() => expect(img.naturalWidth).toBe(120), { timeout: 5000 })
    await userEvent.click(canvas.getByRole("button", { name: "Pause animation: Animated GIF example." }))
    await expect(img).toHaveAttribute("src", "/media/fires.jpg")
    await userEvent.click(canvas.getByRole("button", { name: "Play animation: Animated GIF example." }))
    await expect(img).toHaveAttribute("src", gif)
    // Visibility is tracked on the figure, so move the whole figure out of view.
    img.closest("figure")!.style.transform = "translateY(200vh)"
    await waitFor(() => expect(img).toHaveAttribute("src", "/media/fires.jpg"))
    img.closest("figure")!.style.transform = ""
  },
}

/** Browsing: the arrows beside the picture, the arrow keys or a swipe step through a change's footage, then on into the next change that has any. */
export const Browsing: Story = {
  args: {
    release: {
      ...release,
      entries: [
        {
          ...release.entries[0],
          videos: [{ url: webm, poster: "/media/fires.jpg", caption: "Fire spreads across the grass." }],
        },
        release.entries[1],
        {
          ...release.entries[2],
          screenshots: [{ url: "/shots/battle.jpg", caption: "The ford, found" }],
        },
      ],
    },
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    const [first, second] = release.entries[0].screenshots
    await userEvent.click(canvasElement.querySelector("summary")!)
    await expect(canvas.getByLabelText("Fire spreads across the grass.")).toBeVisible()
    // nothing before the first change's first clip
    await expect(canvas.getByRole("button", { name: "Browse back to the previous change" })).toBeDisabled()
    await userEvent.click(canvas.getByRole("button", { name: "Next image or video" }))
    await expect(canvas.getByRole("img", { name: first.caption })).toBeVisible()
    await expect(canvas.getByText("2 / 3 · Image")).toBeVisible()
    await userEvent.keyboard("{ArrowRight}")
    await expect(canvas.getByRole("img", { name: second.caption })).toBeVisible()
    await userEvent.keyboard("{ArrowLeft}")
    await expect(canvas.getByRole("img", { name: first.caption })).toBeVisible()
    // a swipe to the left is the same as Next
    const stage = canvas.getByRole("img", { name: first.caption })
    const swipe = (type: string, clientX: number) => {
      const touch = new Touch({ identifier: 1, target: stage, clientX, clientY: 100 })
      const touches = type === "touchend" ? [] : [touch]
      stage.dispatchEvent(new TouchEvent(type, { bubbles: true, touches, changedTouches: [touch] }))
    }
    swipe("touchstart", 300)
    swipe("touchend", 180)
    await waitFor(() => expect(canvas.getByRole("img", { name: second.caption })).toBeVisible())
    // past the last picture: over the change with nothing to show, into the next one that has
    await userEvent.keyboard("{ArrowRight}")
    await waitFor(() => expect(canvas.getByRole("img", { name: "The ford, found" })).toBeVisible())
    await expect(canvasElement.querySelector("details[open] h3")).toHaveTextContent(release.entries[2].title)
    await expect(window.location.hash).toBe(`#${release.tag}-${release.entries[2].slug}`)
    // and back the way it came: to the last picture of the change before
    await userEvent.click(canvas.getByRole("button", { name: "Browse back to the previous change" }))
    await waitFor(() => expect(canvas.getByRole("img", { name: second.caption })).toBeVisible())
    await expect(window.location.hash).toBe(`#${release.tag}-${release.entries[0].slug}/3`)
  },
}

/** Enlarge a picture and the whole release is there to browse on the full screen; closing it leaves the page where you stopped. */
export const FullScreen: Story = {
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    const [first, second] = release.entries[0].screenshots
    await userEvent.click(canvasElement.querySelector("summary")!)
    await userEvent.click(canvas.getByRole("button", { name: "Open on the full screen" }))
    const dialog = within(await waitFor(() => screen.getByRole("dialog")))
    await waitFor(() => expect(dialog.getByRole("img", { name: first.caption })).toBeVisible())
    await expect(dialog.getByRole("heading", { name: release.entries[0].title })).toBeVisible()
    await expect(dialog.getByText("1 / 2")).toBeVisible()
    await expect(dialog.getByRole("button", { name: "Previous image or video" })).toBeDisabled()
    await userEvent.keyboard("{ArrowRight}")
    await waitFor(() => expect(dialog.getByRole("img", { name: second.caption })).toBeVisible())
    // the page behind hasn't moved yet: only the full screen answers the keys while it's open
    await expect(canvas.getByText("1 / 2 · Image")).toBeInTheDocument()
    await userEvent.click(dialog.getByRole("button", { name: "Close" }))
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull())
    await waitFor(() => expect(canvas.getByText("2 / 2 · Image")).toBeVisible())
    await expect(window.location.hash).toBe(`#${release.tag}-${release.entries[0].slug}/2`)
  },
}

const filmed = {
  ...release,
  entries: [
    { ...release.entries[0], videos: [{ url: webm, poster: "/media/fires.jpg", caption: "The bridge goes out." }] },
    release.entries[1],
    {
      ...release.entries[2],
      videos: [{ url: `${webm}#ford`, poster: "/media/fires.jpg", caption: "The squad finds the ford." }],
    },
  ],
}

/** The reel: a release's clips back to back on the full screen, each named for its change, stopping on the last. */
export const Reel: Story = {
  args: { release: filmed },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await userEvent.click(canvas.getByRole("button", { name: /Watch the reel/ }))
    const dialog = within(await waitFor(() => screen.getByRole("dialog")))
    await waitFor(() => expect(dialog.getByLabelText("The bridge goes out.")).toBeVisible())
    await expect(dialog.getByRole("heading", { name: filmed.entries[0].title })).toBeVisible()
    await expect((dialog.getByLabelText("The bridge goes out.") as HTMLVideoElement).loop).toBe(false)
    // it turns to the next clip by itself, and stops at the end
    await waitFor(() => expect(dialog.getByLabelText("The squad finds the ford.")).toBeVisible(), { timeout: 10000 })
    await expect(dialog.getByRole("heading", { name: filmed.entries[2].title })).toBeVisible()
    await waitFor(() => expect(dialog.getByRole("button", { name: "Play again" })).toBeVisible(), { timeout: 10000 })
    await userEvent.click(dialog.getByRole("button", { name: "Play again" }))
    await waitFor(() => expect(dialog.getByLabelText("The bridge goes out.")).toBeVisible())
    await userEvent.keyboard("{Escape}")
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull())
  },
}

/** The top of a release: a clip or picture from each change, cut together and named, one tap from its details. */
export const ReleasePreview: Story = {
  args: { release: filmed },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    const preview = within(canvas.getByRole("region", { name: "Preview of this release" }))
    const rows = canvasElement.querySelectorAll<HTMLDetailsElement>("details[name]")
    // held still so the story decides when it turns
    await userEvent.click(preview.getByRole("button", { name: "Pause preview" }))
    await expect(preview.getByRole("button", { name: "Play preview" })).toBeVisible()
    await userEvent.click(preview.getByRole("button", { name: "Preview the next change" }))
    await expect(preview.getByText(filmed.entries[2].title)).toBeVisible()
    await expect(preview.getByText(filmed.entries[2].summary)).toBeVisible()
    await expect(preview.getByText("2 / 2")).toBeVisible()
    // the change on screen is one tap from its details
    await userEvent.click(preview.getByRole("button", { name: /View this change/ }))
    await waitFor(() => expect(rows[2]).toHaveAttribute("open"))
    await expect(within(rows[2]).getByLabelText("The squad finds the ford.")).toBeVisible()
    // a change with nothing to show has no gallery, and doesn't borrow the next change's clip
    await userEvent.click(rows[1].querySelector("summary")!)
    await waitFor(() => expect(rows[1]).toHaveAttribute("open"))
    await expect(within(rows[1]).getByText("Change 2 of 3")).toBeVisible()
    await expect(rows[1].querySelector("video, [data-frame]")).toBeNull()
  },
}

/** Left alone, the preview turns to the next change by itself and comes round again. */
export const ReleasePreviewPlays: Story = {
  args: { release: filmed },
  play: async ({ canvasElement }) => {
    const preview = within(within(canvasElement).getByRole("region", { name: "Preview of this release" }))
    await expect(preview.getByText(filmed.entries[0].title)).toBeVisible()
    await waitFor(() => expect(preview.getByText(filmed.entries[2].title)).toBeVisible(), { timeout: 10000 })
    await waitFor(() => expect(preview.getByText(filmed.entries[0].title)).toBeVisible(), { timeout: 10000 })
  },
}

/** "With footage" leaves only the changes that have a clip to watch. */
export const WithFootage: Story = {
  args: { release: filmed },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(canvasElement.querySelectorAll("details[name]")).toHaveLength(3)
    const toggle = canvas.getByRole("button", { name: /With footage/ })
    await userEvent.click(toggle)
    await expect(toggle).toHaveAttribute("aria-pressed", "true")
    await expect(canvasElement.querySelectorAll("details[name]")).toHaveLength(2)
    await expect(canvas.queryByText(filmed.entries[1].title)).toBeNull()
    await userEvent.click(canvas.getByRole("button", { name: "Browse changes" }))
    await expect(canvas.getByText("Change 1 of 2")).toBeVisible()
    await userEvent.click(toggle)
    await expect(canvasElement.querySelectorAll("details[name]")).toHaveLength(3)
  },
}

/** A before and after pair: one view, a divider to drag (or move with the arrow keys) between the two. */
export const BeforeAndAfter: Story = {
  args: {
    release: {
      ...release,
      entries: [
        {
          ...release.entries[0],
          comparisons: [
            { before: "/shots/battle.jpg", after: "/shots/river_bridge.jpg", caption: "The far bank, bridged." },
          ],
        },
      ],
    },
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await userEvent.click(canvasElement.querySelector("summary")!)
    await expect(canvas.getByRole("img", { name: "Before: The far bank, bridged." })).toBeVisible()
    await expect(canvas.getByRole("img", { name: "After: The far bank, bridged." })).toBeVisible()
    await expect(canvas.getByText("1 / 3 · Before and after")).toBeVisible()
    const slider = canvas.getByRole("slider", { name: "Before and after: The far bank, bridged." })
    await expect(slider).toHaveValue("50")
    // moving the divider uncovers more of "before", and leaves the gallery where it is
    fireEvent.change(slider, { target: { value: "70" } })
    await expect(canvas.getByRole("img", { name: "Before: The far bank, bridged." })).toHaveStyle({
      clipPath: "inset(0px 30% 0px 0px)",
    })
    // on the divider the arrow keys are its own: the gallery doesn't turn the page
    slider.focus()
    await userEvent.keyboard("{ArrowRight}")
    await expect(canvas.getByText("1 / 3 · Before and after")).toBeVisible()
  },
}

/** A link can name one of a change's pictures: opening the change shows that one. */
export const LinkToAPicture: Story = {
  beforeEach: () => {
    window.history.replaceState(window.history.state, "", `#${release.tag}-${release.entries[0].slug}/2`)
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await userEvent.click(canvasElement.querySelector("summary")!)
    await expect(canvas.getByRole("img", { name: release.entries[0].screenshots[1].caption })).toBeVisible()
    await expect(canvas.getByText("2 / 2 · Image")).toBeVisible()
    await expect(canvas.getByRole("link", { name: /Link to this picture/ })).toHaveAttribute(
      "href",
      `#${release.tag}-${release.entries[0].slug}/2`
    )
  },
}

/** The newest release in the site's own changelog (src/changelog.json). */
export const LatestRelease: Story = {
  args: { release: releases[0] },
}

/** The front page's look at the latest release. */
export const WhatsNewSection: Story = {
  render: () => <WhatsNew />,
  parameters: { layout: "fullscreen" },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await expect(canvas.getByRole("heading", { level: 2 })).toHaveTextContent(releases[0].name)
    await expect(canvas.getByRole("link", { name: /The full changelog/ })).toHaveAttribute("href", "/changelog/")
  },
}

export const KindBadges: Story = {
  render: () => (
    <div className="flex gap-2">
      <KindBadge kind="new" />
      <KindBadge kind="improved" />
      <KindBadge kind="fixed" />
    </div>
  ),
}

/** The overview stays concise; detailed notes and source images remain available. */
export const ProgressiveDetails: Story = {
  play: async ({ canvasElement }) => {
    const entry = release.entries[0]
    const disclosure = canvasElement.querySelector("summary")!
    await expect(disclosure).toHaveTextContent(entry.title)
    const details = disclosure.closest("details")!
    await expect(details).not.toHaveAttribute("open")
    await expect(details.querySelector("video")).toBeNull()
    await userEvent.click(disclosure)
    await expect(details).toHaveAttribute("open")
    if (entry.screenshots[1]) {
      await userEvent.click(within(details).getByRole("button", { name: `Image 2: ${entry.screenshots[1].caption}` }))
      await expect(
        within(details).getByRole("button", { name: `Enlarge: ${entry.screenshots[1].caption}` })
      ).toBeVisible()
    }
    await userEvent.click(disclosure)
    await expect(details).not.toHaveAttribute("open")
  },
}

export const Phone: Story = {
  globals: { viewport: { value: "mobile1", isRotated: false } },
  play: async ({ canvasElement }) => {
    await expect(canvasElement.scrollWidth).toBeLessThanOrEqual(document.documentElement.clientWidth)
  },
}

/** Layout review is separate from feature evidence and starts collapsed. */
export const LayoutComparison: Story = {
  args: {
    release: {
      ...release,
      entries: [
        {
          ...release.entries[0],
          layoutComparison: {
            before: "/shots/river_bridge.jpg",
            after: "/shots/battle.jpg",
            caption: "Changelog layout comparison, not gameplay. Matched viewport size.",
          },
        },
      ],
    },
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await userEvent.click(canvasElement.querySelector("summary")!)
    const summary = [...canvasElement.querySelectorAll("summary")].find((element) =>
      element.textContent?.startsWith("Compare changelog layouts")
    )!
    const details = summary.closest("details")!
    await expect(details).not.toHaveAttribute("open")
    await userEvent.click(summary)
    await expect(details).toHaveAttribute("open")
    await expect(canvas.getByText("Changelog layout comparison, not gameplay. Matched viewport size.")).toBeVisible()
    const after = within(details).getByRole("button", {
      name: `Enlarge: After: new changelog layout — ${release.entries[0].title}`,
    })
    await expect(after).toBeVisible()
    await userEvent.click(after)
    await waitFor(() => expect(screen.getByRole("dialog")).toBeVisible())
    await userEvent.keyboard("{Escape}")
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull())
    await userEvent.click(summary)
    await expect(details).not.toHaveAttribute("open")
  },
}

export const LayoutComparisonPhone: Story = {
  ...LayoutComparison,
  globals: { viewport: { value: "mobile1", isRotated: false } },
}

/** Walk the release without accumulating open entries, then return to the overview. */
export const BrowseChanges: Story = {
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    const rows = canvasElement.querySelectorAll<HTMLDetailsElement>("details[name]")
    await userEvent.click(canvas.getByRole("button", { name: "Browse changes" }))
    await expect(canvas.getByRole("button", { name: "Previous change" })).toBeDisabled()
    await expect(canvas.getByText("Change 1 of 3")).toBeVisible()
    await expect(canvas.getByText("The full details").closest("details")!).not.toHaveAttribute("open")
    await userEvent.click(canvas.getByText("The full details"))
    await expect(canvas.getByText("Under fire", { exact: true })).toBeVisible()
    await userEvent.click(canvas.getByRole("button", { name: "Next change" }))
    await waitFor(() => expect(rows[0]).not.toHaveAttribute("open"))
    await expect(rows[1]).toHaveAttribute("open")
    await expect(rows[1].querySelector("summary")!).toHaveFocus()
    await expect(canvas.getByText("Change 2 of 3")).toBeVisible()
    await userEvent.click(canvas.getByRole("button", { name: "Next change" }))
    await expect(canvas.getByRole("button", { name: "Next change" })).toBeDisabled()
    await userEvent.click(canvas.getByRole("button", { name: "Previous change" }))
    await expect(canvas.getByText("Change 2 of 3")).toBeVisible()
    await userEvent.click(rows[1].querySelector("summary")!)
    await waitFor(() => expect(canvas.queryByRole("navigation", { name: "Browse changes" })).toBeNull())
  },
}

export const Gallery: Story = {
  args: {
    release: {
      ...release,
      entries: [
        { ...release.entries[0], videos: [{ url: webm, poster: "/media/fires.jpg", caption: "Fire footage" }] },
      ],
    },
  },
  play: async ({ canvasElement }) => {
    const canvas = within(canvasElement)
    await userEvent.click(canvasElement.querySelector("summary")!)
    await expect(canvas.getByLabelText("Fire footage")).toBeVisible()
    await userEvent.click(canvas.getByRole("button", { name: `Image 2: ${release.entries[0].screenshots[0].caption}` }))
    await expect(canvas.queryByLabelText("Fire footage")).toBeNull()
    await expect(
      canvas.getByRole("button", { name: `Enlarge: ${release.entries[0].screenshots[0].caption}` })
    ).toBeVisible()
    await userEvent.click(canvas.getByRole("button", { name: "Video 1: Fire footage" }))
    await expect(canvas.getByLabelText("Fire footage")).toBeVisible()
    await expect(canvasElement.querySelectorAll("video")).toHaveLength(1)
  },
}

export const BrowseChangesPhone: Story = {
  ...BrowseChanges,
  globals: { viewport: { value: "mobile1", isRotated: false } },
}
