# NotePanda Home | Design review and interface copy

A student opening NotePanda should see today's progress, find the next event and get to a resource in one tap. Keep the same order in light and OLED modes.

## What works

- The yellow notebook and glasses give the study goal a recognizable home. Keep the panda here so shortcuts can be recognizable objects.
- The curved week makes today easy to spot. Keep the date labels, event dots and finger-controlled swipe.
- Six large shortcuts combine a picture with a short label. The labels matter especially for similar paper and document icons.
- The black background separates elevated surfaces in OLED mode. The selected dock item remains yellow in both themes.

## What changed

| Previously | Revised | Why |
| --- | --- | --- |
| Two greetings together, points under the avatar | Salutation and first name beside the avatar, star and points next to the bell | Keep the name easy to scan and separate account actions from rewards. |
| Goal with zero minutes, zero percent and an empty track | Time against target, track and View progress | Show one comparison and make the destination obvious. |
| Add Event opened the calendar | Add event opens the event editor | Remove a second tap. Tapping a specific date still opens its calendar. |
| Three loose metrics directly above shortcuts | One quiet row with a claim highlight | Separate personal progress from navigation. |
| More tools with a PDF icon | Workspace with a document and pencil | Name the actual destination. |

## Copy ready for the app

| Placement | Copy and behavior |
| --- | --- |
| Header | Assalamu Alaikum / {first name}. Fall back to Student when no name is available. |
| Rewards | {points} pts |
| Study card | Today’s study goal · {elapsed} / {target} min · View progress |
| Before studying | Start with the time-of-day greeting. Rotate short suggestions such as “Try one page” and “Pick a topic”. |
| During study | “{remaining}% to go” uses progress against the actual goal. Follow with “Test yourself” or “Review notes”. |
| Goal complete | “Goal reached!” · “Nice work!” · “Take a break” |
| Planner | Add event · Event name · Cancel |
| Search | Search notes, books, lectures… · Search on narrow screens |
| Stats | Streak · This week · Rank. Show Claim only when available. |
| Quick access | Notes · Books · Past papers / Scan · Downloads · Workspace |

Keep greetings optional at large text sizes. Never generate points, ranks or event titles to fill space. Keep the full history and other personalized sections below the shortcuts.

## Design references

- [Nielsen Norman Group on visual hierarchy](https://www.nngroup.com/articles/principles-visual-design/) informs the relative emphasis on elapsed time, the goal and supporting labels.
- [GOV.UK button guidance](https://design-system.service.gov.uk/components/button/) supports short, sentence-case labels describing the action.
- [Android accessibility guidance](https://developer.android.com/guide/topics/ui/accessibility/apps) gives a 48 dp touch target benchmark. Check tightly spaced dates and the dock on a device.
- [WCAG contrast minimum](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) gives a 4.5 to 1 benchmark for ordinary text. Screenshot reviews alone cannot certify compliance.
