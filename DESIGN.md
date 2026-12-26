# Design

CoveDock is planned as a native macOS 26+ companion dock with SwiftUI, AppKit integration, and system Liquid Glass styling. Design should feel at home on macOS while remaining readable, predictable, and useful when extensions are unavailable.

## Product shape

The CoveDock host owns the dock surface and renders extension snapshots as native host UI. Extensions provide content data through CoveDockKit; they do not supply remote SwiftUI views. This keeps placement, sizing, interaction, accessibility, and appearance consistent across extensions.

The shell should remain understandable with no extensions installed. Give clear states for loading, empty, disabled, stale, and unavailable content. A failed extension should not make neighboring content or the dock controls unusable.

## Visual direction

Use Liquid Glass as a system material, not as a substitute for hierarchy. Preserve contrast for text and symbols, show clear grouping and focus, and avoid stacking translucent surfaces where it reduces legibility. Respect system appearance, reduced transparency, contrast, and motion settings. Keep motion brief and tied to a meaningful state change.

Use familiar macOS controls and SF Symbols where appropriate. Maintain consistent spacing, hit targets, and keyboard navigation. Provide VoiceOver labels and meaningful accessibility grouping for dock controls and extension content.

## Extension content

Give extensions a constrained presentation area and predictable host-rendered components. Define supported content types and interaction actions in CoveDockKit. Each snapshot should carry enough information to identify its extension and determine whether content is fresh. Empty or malformed snapshots should resolve to a useful host state.

The clock is the first design prototype. Use it to test the dock's everyday density, update rhythm, resize behavior, and accessibility before broadening the extension content model.

## Validation

Unified uses one glass background. Islands applies separate backgrounds in a shared glass container. Both use a 10-point gap, headline and body styles, and a 44-point square information target. Increased contrast or reduced transparency selects a system window background with an outline. Long labels truncate in the middle and retain their full accessibility name.

Review prototypes at common window sizes and appearance modes, with no extensions, with the clock enabled, and with an extension unavailable. Validate the actual macOS 26 APIs before making Liquid Glass or extension behavior a hard dependency.

## Widget feedback

Pointer feedback changes the fill of a fixed overlay over 120 ms. Edge reveal fades the panel in over 140 ms. Reduce Motion removes both interpolations. The 220 ms dwell and 500 ms dismissal delays remain independent of animation. Reordering uses one insertion indicator and commits only on a valid drop. Keyboard selection uses a separate accent outline.
