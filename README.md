# Framecheck

A Mac app for planning Instagram posts. Drop in your photos, choose one of Instagram's aspect ratios for the whole post, reframe each photo, and see how the post will look in the feed, as a story and on your profile grid before you post it.

## Features

- **Import**: drag photos or a whole folder onto the window, use **Add Photos…** (⌘O), drop them on the Dock icon, or use *Open With → Framecheck* in Finder. HEIC, JPEG, PNG and anything else macOS can read all work, and iPhone rotation is handled.
- **Aspect ratios for every photo**: 1:1, 4:5, 3:4, 1.91:1 and 9:16 (story), from the toolbar or ⌘1–⌘5. Instagram gives every photo in a carousel the same ratio, so the ratio is set for the whole post.
- **Crop editor**: drag to reposition, pinch or use the slider to zoom, and double-click to reset. The parts of the photo that get cut off are shown dimmed, and a rule-of-thirds grid appears while you adjust. Each photo keeps its framing when you switch ratios.
- **Carousel order**: drag photos in the sidebar to reorder them. The first one is the cover. Framecheck warns you when a post has more than 20 photos.
- **Live preview** (right panel, or its own window with ⇧⌘P):
  - **Post**: the feed post with a header, carousel arrows, the `1/4` counter, dots, actions and caption. In 9:16 it shows a story screen instead.
  - **Profile Grid**: your profile with the post's cover cropped to the 3:4 grid thumbnail. You can also show every photo as a separate post.
  - A light/dark toggle, plus an editable username and caption.
- **Saves itself**: photos, order, crops, ratio and caption are kept in `~/Library/Application Support/Framecheck` and come back when you reopen the app or update it. Imported photos are copied there, so moving or deleting the originals doesn't break the post. *Post → Remove All Photos…* starts a new post.
- **Export** (⌘E): saves each photo cropped at Instagram's resolution (1080×1080, 1080×1350, 1080×1440, 1080×566 or 1080×1920) as numbered JPEGs in a new folder, ready to AirDrop to your phone.

## Build and run

Requires macOS 14+ and Swift 6 (Xcode 16 or later).

```bash
./scripts/build-app.sh      # builds build/Framecheck.app (universal)
open build/Framecheck.app
```

After changing the code, `./scripts/run.sh` rebuilds, quits the running app (which saves first) and reopens it with your post as you left it.

To open with photos straight away:

```bash
open build/Framecheck.app --args ~/Pictures/a.jpg ~/Pictures/b.heic
```

Run the tests with `swift test`.

## Layout

- `Sources/FramecheckCore`: aspect ratio presets, crop math, image loading and export. This code has no UI and is unit-tested.
- `Sources/Framecheck`: the SwiftUI app (sidebar, crop editor, phone preview).
- `Tests/FramecheckTests`: tests for the crop math and export.

## Ideas / roadmap

- Save and reopen projects (keep photos, order, crops and caption)
- Import your current grid (screenshots or exported posts) to see the new post next to your existing ones
- Choose the grid thumbnail crop separately, like Instagram does
- Text-safe-area overlays for stories and reels
- Filters/adjustments, and an app icon
