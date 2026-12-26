# MakingStories

Turns one long video into story-sized vertical clips.

Any video editor does this, but most of the time it's overkill and it's tedious: a ten-minute video becomes twenty
30-second clips, and every one of them needs the frame moved so the subject is actually inside
a 9:16 crop. This does only that job. Drop a video in, it cuts at 30 seconds, you frame each
clip, you export.

## Building

```
./build.sh
```

Produces `build/MakingStories.app`. Needs only the Xcode Command Line Tools — no Xcode, no
package manager, no dependencies. Subject tracking uses Vision, which ships with macOS.

## Using it

Drop a video on the window (or ⌘O). It's cut into 30-second clips straight away, so the common
case needs no setup at all.

**Cuts.** `M` cuts at the playhead. Drag the white markers on the timeline to move a cut,
double-click one to remove it. **Every 30s** re-cuts the whole thing, **One Clip** removes every
cut.

**Framing.** Drag on the video to move the 9:16 frame. Scroll over the video to zoom, or use
⌘−/⌘+; the percentage readout is a button that puts you back to 100%. Zoom below 100% opens the
frame out past the footage and gives you bars, which is sometimes what you want. **Apply to All**
gives every clip the current clip's framing.

**Following a moving subject.** **Track** analyzes the clip and pans to follow whoever's in it —
Vision looks for a face, then a person, then whatever it reads as salient, so footage with nobody
in it still follows something. Note that a clip with no room to pan can't do anything: an
already-vertical source at 100% zoom is the whole frame, so zoom in first.

**Keyframes**, for when there are several people and only you know which one matters. Put the
playhead where you want it, frame the shot, press `K`. Move the playhead, drag the frame, and it
keyframes again automatically. Diamonds appear on the timeline — click to jump to one,
double-click to remove it. **Clear Pan** drops back to a fixed frame.

**Two frames at once**, for when there's someone on each side of the shot and both need a story.
**Add Frame** puts a second frame on the opposite side; each clip can hold up to four, lettered
and colored on the video. Click a frame or its letter to work on it. Zoom, keyframes and
**Track** act on the one selected, and with more than one frame, Track follows whoever is
nearest that frame instead of whoever is biggest, so A and B stay on their own people. Each frame
exports as its own run of stories: `_A_01`, `_A_02` and `_B_01`, `_B_02`. Captions and letterbox
are shared.

**Letterbox and captions**, for the Reels and TikTok format with text above and below the
footage. Pick a band — **4:5**, **1:1**, **16:9** — or set the top and bottom bars separately. The
footage is cropped to fit the band, so a 1:1 band means a square crop, and the frame you drag on
the source takes that shape. Each clip has its own top and bottom text; **Apply Text to All
Clips** copies the current clip's to the rest. Any installed font, with a short list of good
caption faces at the top, and switching family keeps the weight you had so a bold caption stays
bold. Text that fits in its bar is centered in it; text that doesn't sits over the footage with a
shadow, clear of the app chrome Reels and TikTok draw at the top and bottom of the screen.

The preview beside the source is the export — it shows the exact image that gets burned in. The
letterbox and text styling are remembered between launches, so a campaign is set up once, not per
video.

**Choosing what to export.** Every clip has a checkmark badge on the timeline; click it to leave
that clip out. **Only This** exports just the clip under the playhead. Numbering runs over what
you actually picked, so skipping the second of three gives you `_01` and `_02`, not `_01` and
`_03`.

⌘Z undoes all of it. A drag is one step, not forty.

## Export

⌘E. Clips land in `<name> Story/` on the Desktop, named after the editable field in the footer.
1080×1920 H.264, audio kept, no Finder window thrown in your face afterwards.

Mute (`S`) is preview only — exported clips keep their sound.
