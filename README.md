# Argument Tracker

An iPad app for flowing debate rounds. Judges and debaters lay out each argument as a note card on a free-form map, link responses to the arguments they answer, and see dropped arguments glow amber. The judge then drags the decisive clashes onto a decision tray that drafts the written ballot.

CIS 4120 final project · Team: **Sachith Mankala, Roshni Aneja, Maria Ramos**

Built natively with **Swift + SwiftUI + PencilKit** for iPad in landscape.

---

## Run it on an iPad (no paid developer account needed)

1. Install Xcode (26 or newer) on a Mac and open `ArgumentTracker.xcodeproj`.
2. Select the **ArgumentTracker** target, then **Signing & Capabilities**. Under **Team**, pick your Apple ID (Xcode > Settings > Accounts > add a free Apple ID). If Xcode says the bundle ID is taken, change `edu.upenn.cis4120.argumenttracker` to something unique.
3. Connect the iPad by cable and trust the computer. On the iPad, turn on **Settings > Privacy & Security > Developer Mode** and restart when asked.
4. Choose the iPad as the run destination and press **Run** (⌘R).
5. The first launch may be blocked. On the iPad, go to **Settings > General > VPN & Device Management**, then trust your developer certificate.

> A free Apple ID signs the app for 7 days. Re-run from Xcode before demos.

Compile-check from Terminal (no simulator or signing needed):

```sh
xcodebuild -project ArgumentTracker.xcodeproj -scheme ArgumentTracker \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

The app opens with a fully flowed demo Public Forum round and four sample research files. You can add more demo rounds from the home screen with **Add demo round**.

---

## Technical requirements: where each one lives

| # | Requirement | How to see it in the app | Code |
|---|---|---|---|
| 1 | Hello world | Home > **Style guide** menu > **Hello World** | `Views/StyleGuide/HelloViews.swift` |
| 2 | Hello styles: #2563EB, #DC2626, #F59E0B, #1F2937; Inter Regular/Semibold/Bold; GitBranch, AlertTriangle, Gavel, Timer, Flag | Home > **Style guide** | `Design/Theme.swift`, `Views/StyleGuide/HelloViews.swift`, `Assets.xcassets/icon-*` |
| 3 | Apple Pencil handwriting in **Their response** and **My response** with write, erase, undo, and save; palm rejection; map navigation never draws | Tap a card, then tap it again to open it. Write in either pad. | `Views/Card/PencilPad.swift` (PencilKit `drawingPolicy = .pencilOnly`, per-pad `UndoManager`, saved into the card on every stroke) |
| 4 | Link cards after creation | Select a card, tap **Link** (in the card panel or long-press menu), then tap the target card | `Models/RoundLogic.swift` `link(_:_:kind:)`, `Views/Map/FlowMapView.swift` `LinkLayer` |
| 5 | Interactive argument map: navigate, select, open a card, return without losing your place | Cards sit anywhere on one big map: drag a card to move it, drag empty space to pan, pinch or use +/− to zoom. Cards open in a side panel, so the map stays where it was. | `Views/Map/FlowMapView.swift`, `Views/Map/FlowTab.swift` |
| 6 | Keyword-based research suggestions from uploaded research; handwriting converted to text or supplemented with typed keywords | Card panel > **Research suggestions**, or the **Research** tab. **Convert to text** under each pad uses on-device Vision. | `Logic/KeywordMatcher.swift`, `Logic/TextExtraction.swift`, `Views/Research/ResearchView.swift` |

Everything is saved to a JSON file on the iPad after every change, so links, notes, handwriting and timers survive switching cards and relaunching. It also works offline (`Store/AppStore.swift`).

## Features from user research

- **Fast entry** (Interview 1): type in the bar at the bottom of the map and press return. It follows the live speech, and double-tapping empty map space adds a card right there. The keyboard stays up for the next argument. Apple Pencil Scribble works in these fields too.
- **Answer while logging** (Interview 6): tap the argument being answered, then type the response. It's linked automatically and placed next to the card it answers.
- **Shorthand** (Interview 3): start an entry with `NUQ`, `T/L`, `NL`, `NI`, `AC`, `EV`, `FW`, `IMP`, `WGH`, `EXT`, `NEW`, or `?` and it becomes a tag. Typing `#EV` anywhere in the entry also works.
- **Dropped detection**: a card glows amber once the other side's next answering speech has finished with no response linked to it. "Late" answers are marked separately. If a response was given but not flowed, the judge can mark the card addressed by hand.
- **Formats** (Interview 6): Public Forum (8 speeches), Lincoln–Douglas, Policy, and Parliamentary (APDA), each with the right speech order, times, and prep.
- **Timers at the top** (Interview 6): a speech timer, a segment timeline (including crossfire and cross-ex), and prep timers for each side. Moving to the next speech updates the dropped status.
- **Color groups** (Interview 6): six renamable topic colors, separate from the blue/red side colors. Tap one in the filter bar to focus on it.
- **Free-form map**: no fixed columns. Drag cards anywhere; More > Arrange cards by clash tidies them into one band per clash. Each card can optionally say who's speaking: its speech (side and role), or just a side, plus a speaker name.
- **Judge notes panel** (Notes button) and per-speech notes between speeches (Interview 6).
- **Prep view** (Interview 6, Q4): a list of opposing arguments you still need to answer, plus dropped arguments of yours to extend.
- **Decision tray → ballot** (Idea; Interviews 2 and 4): drag the decisive cards onto the Decision tray button, pick a winner, rank the clashes, and **Draft RFD** writes an editable ballot from the threads and drops. Copy or share it.
- **Autosave and offline** (Interview 5).

## Project structure

```
ArgumentTracker/
  App/            entry point, navigation
  Design/         style tokens, Inter registration, icons, shared components
  Models/         Round, ArgumentCard, CardLink, formats, dropped logic, demo data
  Logic/          shorthand parser, keyword matcher, RFD generator, Vision/PDF text extraction
  Store/          JSON autosave
  Views/          Library, Workspace (header + timers), Map, Card, Research, Ballot, StyleGuide
  Resources/Fonts Inter (SIL OFL 1.1)
  Assets.xcassets Lucide icons (ISC) as vector PDFs, app icon (a stack of note cards)
```

## Credits and AI use

- **AI-generated code:** the Swift code in this repository was written with **Claude Code (Anthropic)** from our technical requirements, user research, and Figma Make hi-fi prototype. Every source file has a header saying so. The team reviewed, tested, and is responsible for all of it, and can explain each design choice.
- **Design:** the visual design follows our Figma Make hi-fi prototype (warm paper surfaces, serif headings, a segmented Argument map / Research header).
- **Inter** typeface by The Inter Project Authors, SIL Open Font License 1.1 (`docs/INTER-FONT-LICENSE.txt`).
- **Lucide** icons (git-branch, triangle-alert, gavel, timer, flag), ISC License (`docs/LUCIDE-LICENSE.txt`).
- Demo round content and research briefs in `Models/SampleData.swift` are illustrative demo data, not real evidence.
