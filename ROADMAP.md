# CoveDock roadmap

GitHub tracks current status. Each issue includes a goal, work, verification and prerequisites. Follow the dependency links before starting. Milestones have no fixed dates.

The first decision is whether a separately installed provider can deliver a clock snapshot and stop work reliably. Record a blocker in M1 before committing to a runtime design.

## [M0 — Project foundations](https://github.com/alexlewiscode/covedock/milestone/1)

Give contributors a roadmap, review process and repeatable checks.

- [#1 Publish the project roadmap](https://github.com/alexlewiscode/covedock/issues/1)
- [#2 Define contribution and reporting channels](https://github.com/alexlewiscode/covedock/issues/2)
- [#3 Record the extension boundary](https://github.com/alexlewiscode/covedock/issues/3)
- [#4 Define appearance and energy requirements](https://github.com/alexlewiscode/covedock/issues/4)
- [#5 Check repository links on pull requests](https://github.com/alexlewiscode/covedock/issues/5)

## [M1 — Technical prototype](https://github.com/alexlewiscode/covedock/milestone/2)

Prove a standalone clock can stop work and be removed cleanly.

- [#6 Validate a custom extension point](https://github.com/alexlewiscode/covedock/issues/6)
- [#7 Prototype a nonactivating glass panel](https://github.com/alexlewiscode/covedock/issues/7)
- [#8 Exchange a clock snapshot over XPC](https://github.com/alexlewiscode/covedock/issues/8)
- [#9 Display the external clock end to end](https://github.com/alexlewiscode/covedock/issues/9)
- [#10 Measure work after disabling the clock](https://github.com/alexlewiscode/covedock/issues/10)
- [#11 Test removal and reinstall](https://github.com/alexlewiscode/covedock/issues/11)
- [#12 Decide whether the prototype meets release needs](https://github.com/alexlewiscode/covedock/issues/12)

## [M2 — Dock engine](https://github.com/alexlewiscode/covedock/milestone/3)

Position a companion dock reliably across displays and Spaces.

- [#13 Create the macOS app and package targets](https://github.com/alexlewiscode/covedock/issues/13)
- [#14 Run builds and tests in CI](https://github.com/alexlewiscode/covedock/issues/14)
- [#15 Implement the floating Dock window](https://github.com/alexlewiscode/covedock/issues/15)
- [#16 Anchor to screen edges](https://github.com/alexlewiscode/covedock/issues/16)
- [#17 Handle display and Space changes](https://github.com/alexlewiscode/covedock/issues/17)
- [#18 Implement auto-hide and reveal](https://github.com/alexlewiscode/covedock/issues/18)
- [#19 Persist layouts and preferences](https://github.com/alexlewiscode/covedock/issues/19)
- [#20 Add menu bar controls and login settings](https://github.com/alexlewiscode/covedock/issues/20)

## [M3 — Clear Glass](https://github.com/alexlewiscode/covedock/milestone/4)

Deliver accessible glass layouts and predictable interactions.

- [#21 Build the adaptive glass surface](https://github.com/alexlewiscode/covedock/issues/21)
- [#22 Lay out Unified and Islands modes](https://github.com/alexlewiscode/covedock/issues/22)
- [#23 Reorder widgets by drag or keyboard](https://github.com/alexlewiscode/covedock/issues/23)
- [#24 Design hover and reveal transitions](https://github.com/alexlewiscode/covedock/issues/24)
- [#25 Expand and dismiss widget details](https://github.com/alexlewiscode/covedock/issues/25)
- [#26 Audit VoiceOver and keyboard navigation](https://github.com/alexlewiscode/covedock/issues/26)
- [#27 Expose appearance settings](https://github.com/alexlewiscode/covedock/issues/27)

## [M4 — Extension platform](https://github.com/alexlewiscode/covedock/milestone/5)

Run independent widgets with bounded work and recover from failures.

- [#28 Define the CoveDockKit snapshot contract](https://github.com/alexlewiscode/covedock/issues/28)
- [#29 Track discovery and user enablement](https://github.com/alexlewiscode/covedock/issues/29)
- [#30 Validate messages at the XPC boundary](https://github.com/alexlewiscode/covedock/issues/30)
- [#31 Own provider lifetimes per session](https://github.com/alexlewiscode/covedock/issues/31)
- [#32 Schedule updates by demand](https://github.com/alexlewiscode/covedock/issues/32)
- [#33 Recover from provider failures](https://github.com/alexlewiscode/covedock/issues/33)
- [#34 Explain permissions per integration](https://github.com/alexlewiscode/covedock/issues/34)
- [#35 Render snapshots and dispatch actions](https://github.com/alexlewiscode/covedock/issues/35)
- [#36 Build extension management settings](https://github.com/alexlewiscode/covedock/issues/36)

## [M5 — Public MVP](https://github.com/alexlewiscode/covedock/milestone/6)

Validate and distribute v0.1.0 with five basic tools.

- [#37 Ship the clock widget](https://github.com/alexlewiscode/covedock/issues/37)
- [#38 Launch pinned applications](https://github.com/alexlewiscode/covedock/issues/38)
- [#39 Open user-selected folders](https://github.com/alexlewiscode/covedock/issues/39)
- [#40 Show battery and charging state](https://github.com/alexlewiscode/covedock/issues/40)
- [#41 Add separators and flexible spacers](https://github.com/alexlewiscode/covedock/issues/41)
- [#42 Guide first launch and empty states](https://github.com/alexlewiscode/covedock/issues/42)
- [#43 Profile the full MVP and disabled state](https://github.com/alexlewiscode/covedock/issues/43)
- [#44 Rehearse signing and notarisation](https://github.com/alexlewiscode/covedock/issues/44)
- [#45 Publish v0.1.0 after release review](https://github.com/alexlewiscode/covedock/issues/45)

## [M6 — Feature expansion](https://github.com/alexlewiscode/covedock/milestone/7)

Add optional productivity and system widgets without expanding the idle host.

- [#46 Show upcoming calendar events](https://github.com/alexlewiscode/covedock/issues/46)
- [#47 List and complete reminders](https://github.com/alexlewiscode/covedock/issues/47)
- [#48 Select a weather service and cache forecasts](https://github.com/alexlewiscode/covedock/issues/48)
- [#49 Prototype supported music controls](https://github.com/alexlewiscode/covedock/issues/49)
- [#50 Add CPU and memory widgets](https://github.com/alexlewiscode/covedock/issues/50)
- [#51 Show local network throughput](https://github.com/alexlewiscode/covedock/issues/51)
- [#52 Browse recent downloads](https://github.com/alexlewiscode/covedock/issues/52)
- [#53 Search local items](https://github.com/alexlewiscode/covedock/issues/53)
- [#54 Save separate layouts per display](https://github.com/alexlewiscode/covedock/issues/54)

## [M7 — Community ecosystem](https://github.com/alexlewiscode/covedock/milestone/8)

Help independent developers build, test and share extensions.

- [#55 Publish a standalone extension starter](https://github.com/alexlewiscode/covedock/issues/55)
- [#56 Provide a provider compatibility test suite](https://github.com/alexlewiscode/covedock/issues/56)
- [#57 Set community submission and review rules](https://github.com/alexlewiscode/covedock/issues/57)
- [#58 Validate gallery metadata](https://github.com/alexlewiscode/covedock/issues/58)
- [#59 Browse compatible extensions](https://github.com/alexlewiscode/covedock/issues/59)
- [#60 Document accessible widget examples](https://github.com/alexlewiscode/covedock/issues/60)

## [M8 — Dock, menu bar and Settings redesign](https://github.com/alexlewiscode/covedock/milestone/9)

Start with shared Xcode schemes and the glass design system (#92–#93). Follow with mixed-width tiles and live cards (#94–#96), the picker and editing (#97–#98), Settings and menu bar controls (#99–#101), then verify accessibility, layout and resource use (#102).
