# iOS Host Feature Selection

Status: draft v3, under design review.

A release AOT-only build should be able to leave out the parts of the UIKit host
that its app and embedder don't use. The compiler works out what the app needs,
the embedder declares the public API it calls, and a generated config header
carries the result to the host and to everyone who imports it. A feature
mismatch then fails when the code compiles, links or registers, rather than
turning up as a missing view at run time.

## At a Glance

- **29.2% less code:** PulseFeed drops from 190,380 B to 134,796 B of `.text`, and
  from 321,728 B to 230,104 B raw, when it keeps only scrolling.
- **9.51x becomes 6.73x:** that's the remaining gap to the handwritten SwiftUI
  PulseFeed at 20,028 B of `.text`, measured on the same toolchain. SwiftUI's
  framework lives in the operating system, so the gap won't close this way.
- **A host-only estimate for a fuller app:** keeping everything AlienPic uses and
  dropping remote images, physics and host primitives saves 15,424 B of code on
  the PulseFeed link. AlienPic itself wasn't measured, and its current Release
  build wouldn't trim at all because it loads bytecode.
- **Nothing trims by default:** the shared package, the CLI default and every
  bytecode or reload build keep the full host.

I measured a gated spike on a Mac rather than adding up symbols, and the trimmed
PulseFeed accepted all 3,000 simulator scroll turns. Section 1 gives the recipe.

## 1. Why the host is most of the app, and what I measured

PulseFeed contributes 3,424 B of its 190,380 B of `.text`. The host side
contributes 110,748 B, made up of `AMUIKitHost.m`, the iOS reconciler and the two
host leaves, while the cross-platform engine accounts for most of the remaining
76 KB. Objective-C metadata and stubs add about 50,908 B to the raw file on top
of that, outside `.text` entirely.

Dead stripping already runs and works well on plain C, but the host defeats it.
Generic dispatch in `ui_str` keeps every view kind alive, the class list roots
public methods that nothing calls, and a delegate protocol emits the name and
type of every optional method. The fix therefore has to happen before the
compiler sees the host.

### The recipe

- Base `3c430026`, with `ext/touch` copied unchanged except for gates added to
  `AMUIKitHost.m` and its three internal headers. The spike isn't in the tree, so
  its numbers are evidence for this design rather than a gate anyone can rerun
  yet. Phase 1 turns this recipe into a checked-in script that anyone with a
  Mac can replay, and Phases 2 and 3 remeasure from the real gates. No size
  budget ratchets from the spike numbers themselves.
- Xcode 27.3, Apple clang 21.0.0, iPhoneOS 27.3 SDK, arm64, minimum iOS 17.0.
- C and Objective-C at `-Oz -mno-outline -DALIEN_TOUCH_RELEASE
  -DALIEN_TOUCH_AOT_ONLY`, matching `bench/touch/bench_clean_aot_compile.aln`.
  Leaves came from `--alien-s --hidden -O2 --verify-ir`, with `-Os` for the codec
  leaf and `--allow-fp-simd` for the UIKit leaf. The app object was the direct
  ARM64 PulseFeed object, 4,910 B, and the link used `-Wl,-dead_strip` against
  UIKit, Foundation, CoreGraphics, QuartzCore and ImageIO before `strip -x`.
- Each variant defined one feature to 0, with dependents where the code requires
  them, and linked the whole app again. Combined builds were measured separately,
  because features share selectors and helpers and the numbers don't add up.
- The all-on spike matched the unmodified `.text` exactly at 190,380 B. Its raw
  size ran 64 B larger from spike bookkeeping. Equal code size isn't byte
  identity, and section 7 says what the finished version changes by default.
- Generated packages don't get the benchmark flags, since Xcode compiles package
  C at `-Os`. At `-Os` throughout, PulseFeed went from 200,384 B to 143,820 B of
  `.text`, so the saving doesn't depend on flags users can't have.
- Host compiles took 0.51 s full and 0.31 s for the PulseFeed selection on that
  Mac, one run each. Phase 4 needs proper timing before publishing either.

The checked-in benchmark reports 196,036 B for Alien and 19,700 B for SwiftUI on
an older Xcode and tree, which is why this design compares only numbers taken
together. Raw size also moves in page steps, so the argument rests on `.text`,
metadata and gzip.

## 2. The decision in brief

Fifteen feature bits, chosen at view-kind, security or public-API boundaries.
Property animation didn't make the cut, because 938 B of content isn't worth a
permanent bit that can silently remove motion. Host primitives stay one bit
until a real embedder needs half of it.

- **The compiler derives app features** from checked MIR, and anything it can't
  prove stays on.
- **The embedder declares public API.** Physics, deep links, list primitives and
  the standard services aren't visible in app source, and neither are calls like
  `primaryScrollView` or `registerNativeViewKind:`.
- **A generated config header carries the selection**, so the host, the
  reconciler, the SwiftUI bridge, TouchKit and the app delegate all read the same
  values. Target settings can't do this: SwiftPM doesn't pass one target's
  `cSettings` to the targets that import it. A generated package puts the config
  beside its copied `AMUIKitHost.h`, while in-tree builds get a generated
  directory per configuration, because one file inside `ext/touch/ios/` would
  apply to every configuration in the checkout.
- **Checks land before gates.** No switch becomes reachable until the check that
  guards it exists and has a failing test.
- **Only AOT-only builds trim.** Bytecode and reload builds stay full, while an
  AOT-only Debug build may trim so mismatches surface early.

The reconciler, runtime and leaves stay as they are. Gating the Objective-C host
still reclaims C, because a helper whose only caller disappears becomes dead.
Physics is the clearest case, since removing the display-link methods takes
the animation engine with them. The leaves are otherwise mixed
bags, and the UIKit leaf gave up only 1,792 B in the PulseFeed build.

## 3. The features

Savings are `.text` first, then the metadata and constants that went with the
code. For several features the metadata is the bigger half.

**`presentation`, 7,520 B and 5,142 B.** Navigation, native sheets and alert
cards as one feature, since they share the planner, overlay builder and
dismissal paths. It owns `ui_present`, `pushOverlay`, `addPresChrome`,
`attachPresentedBody`, `nodeHasChromeNav`, `animateNav`, `dismissControl`,
`presentNativeSheet`, `bindSheetDismissal`, `dropModals` and `asView`, the
`topPresentation*`, `presentationEpoch`, `activeInstanceId`, `dismissSheet:` and
`dismissPresentation:` selectors, `AMUIKitSheetDelegate`, the sheet presentation
classes and both presentation delegate protocols, plus modal and sheet state. The
ops table leaves `present_stack` null, and the reconciler already rejects that
during validation, before it mutates any view.

**`semantic-chrome`, 5,472 B and 1,906 B.** The `chrome:` roles behind navigation
bars, tab bars, cards and glass pills: `applyChromeRole`, `clearChromeRole`,
`applyChromeStyle`, `applyChromeRootTheme`, `syncChromeLayout`, `chromeColor`,
`chromeTintFor`, `activeTintedChromeColorForNode`, `applyTintedChromeColor`,
`walkDescendantColors`, `restoreNodeColor` and `restoreTintedChromeSubtree`,
with `UIVisualEffectView`, `UIBlurEffect` and the blur, role and theme state.
`setNodeFg` stays for ordinary foreground color, and `chromeBits` stays as an
integer that's always zero, since property routing reads it on every write.

**`images`, 7,392 B and 7,016 B with remote included.** Bundled assets, symbol
icons, placeholders and prefetch: `photoAssetCache`, `sfTemplate`, `cachePhoto`,
`preparedForDisplay`, `bundledPhotoPath`, `prefetchBundledPhotoSiblings`,
`cancelImageLoad`, `imageGenOwner`, `decodeBundledOffMain`, `applyCachedPhoto`,
`showPlaceholder` and `loadBundledImageOffMain`, plus the image arms of `ui_str`,
`ui_i32`, `ui_create` and view recycling, and the icon reads in `setNodeFg` and
`syncAccessibility`. `UIImageView`, `UIImage`, `UIImageSymbolConfiguration` and
the decode queue go with it.

**`remote-images`, 2,176 B and 4,224 B alone.** `fetchRemoteImage`, the redirect
delegate and `setAllowedImageHosts:`, with `NSURLSession` and its two delegate
protocols. Those protocols name seventeen optional methods, which is why the
metadata saving is roughly twice the code. The allowlist goes with the code it
guarded, since a build without remote images can't fetch.

**`text-input`, 2,592 B and 2,820 B.** `applyPendingText`, `focusIfDesired`,
`textFieldDidBeginEditing:`, `viewDidAppear:` and the text arm of
`controlChanged:`, plus `UITextField` and `UITextFieldDelegate`. Keyboard frame
tracking doesn't belong here. An embedder-owned text field or share sheet can
raise the keyboard over an app with no text input, and today the viewport gets
that inset, so the observers stay in the core.

**`controls`, 1,184 B and 558 B.** `UIButton` and `UISwitch`, with
`buttonTouchDown:`, `buttonTouchUp:`, the toggle arm of `controlChanged:` and the
button arms of `ui_create`, `ui_bind` and `ui_str`.

**`gestures`, 1,504 B and 1,280 B.** The five recognizer classes and
`UIRefreshControl`, the recognizer and refresh arms of `ui_bind`, the refreshing
property and the gesture form of `touchFired:`. Press feedback compiles in when
either controls or gestures is on, since a tap on a box pops like a button.

**`scrolling`, 4,600 B and 2,335 B.** `ui_window`, `ui_scroll`, `snapScroll`,
`stopNativeScroll`, `pendingScroll`, `scrollViewDidScroll:`,
`sampleScroll:retry:`, `primaryScrollView` and `<UIScrollViewDelegate>`. The ops
table leaves `list_window` and `scroll_to` null. Two side effects are worth
naming: the reconciler's scroll calls become dead for 996 B, and the availability
check for `stopScrollingAndZooming` was this binary's only reason to link the
version check, worth 1,144 B that another app may not see.

**`native-views`, 4,000 B and 3,344 B.** `mountNativeHostedViewIfReady`,
`destroyNativeHostedView`, `nameHosted`, `storedLabel`, `heldLabel` and
`registerNativeViewKind:create:update:destroy:`, with `AMUIKitNativeFactory`, the
registry and the label hand-back in `dealloc`.

**Effects, in three layers.** A timer-only app, an app with its own service and an
app that wants the clipboard have little in common.

- `effects`, 3,328 B and 1,018 B in the spike: the dispatch loop,
  `dispatchBatch:` and `deliverReceipt`, including timers, haptics and the
  receipts that retire pending slots. `dispatchCommittedEffects` stays, because
  twelve call sites use it, but it checks for pending effects and reports them
  rather than dropping them. That check keeps the effect reader live where the
  spike let it die, so the finished saving will be a little smaller than
  3,328 B and Phase 3 remeasures it before any budget uses it.
- `native-effects`, 1,088 B and 502 B: `registerNativeEffectService:handler:`, the
  registry and the service arm. Without it a native effect still gets a
  policy-denied receipt, since dropping one would leak the pending slot.
- `standard-effects`, 4,032 B and 1,519 B: `registerStandardNativeEffects`, the
  clipboard, open-URL and share handlers, their validators, `UIPasteboard` and
  `UIActivityViewController`. This is an embedder choice. The validator move into
  the iOS leaf will shrink it by up to about 1,300 B, and Phase 2 remeasures it
  when the embedder gates land.

All three off together saved 7,616 B of code and 2,809 B of metadata.

**`physics`, 8,448 B and 2,969 B.** `recordSlot`, the display-link methods,
`onTick:`, the spring and hero entry points, `CADisplayLink`, the engine and its
slots. Most of the code isn't in the host: the engine, measured before its C moved
to `am_anim_abi.als`, contributes 6,196 B and dies with the methods. Property animation uses
UIKit's own animator, so nothing else calls the solver.

**`host-primitives`, 4,704 B and 1,141 B.** `applyAmbsChunk:`, the three
variable-height list methods, sticky headers and the gesture reducers. Again the
C side dominates, and the public C entry points stay in the source for embedders
who call them directly. `applyAmbsChunk:` carries one extra condition, because a
raw chunk can drive any user-interface feature: section 7 shows the method only
when host primitives and every feature a patch can reach are on.

**`deep-links`, 1,408 B and 307 B.** `setAllowedDeepLinkHosts:`,
`handleDeepLinkURL:` and the drain after each viewport update. Removing that
drain is what lets the reconciler's queue and route validation die.

Turning off physics, primitives, deep links and standard effects together saved
18,656 B of code and 10.3% of gzip. That's available to an embedder who uses none
of the public extras, and it needs no compiler analysis.

Dependencies get closed by the tool and again by the header, so a hand-written
set can't produce a build that doesn't compile. Remote images need images,
standard effects need native effects need effects, the callback proxy follows
remote images or physics, and the heart-burst chrome arm needs both chrome and
images. Presentation uses a scroll view for its body without needing scrolling,
since that body has no delegate and sends no samples.

## 4. What always stays

- The ops the reconciler requires, with their feature arms shrunk. In the
  PulseFeed build `ui_str` fell from 4,388 B to about 800 B and `ui_bind` from
  1,320 B to 392 B, which shows where much of the money was.
- Containers, text and spacers, with frames, z-order, colors, borders, opacity,
  clipping, transforms and property animation.
- Accessibility, always. This design won't offer a bit that turns off labels,
  roles, traits or test identifiers, and the UI tests find things through them.
- Text measurement, fonts, Dynamic Type, the viewport, safe areas, keyboard
  insets, view pooling and the node map.
- The runtime, layout, reconciliation, codec, value constructors, reconciler and
  leaves, plus the stack protector and unwind information. Safety and
  debuggability aren't for sale here.

## 5. Working out what the app needs

`lib/touch/aot_native_features.aln` already walks the checked MIR of a whole
module for the SwiftUI and Compose ejectors, and its rule is the right one:
anything it can't prove falls back to the superset. Three properties make that
sound. `MEMkVNode` carries the kind as a literal, so no value from data can invent
one. The walker visits every function rather than the reachable ones, which
over-approximates in the safe direction. Views and effects each have one
construction form, so scanning those covers everything the app can return,
including values it stored in state.

The analyzer needs four additions, each constant work per node.

- **String property ids.** The mask keeps scalar ids and collapses accessibility
  strings into one bit, while dropping the rest of 100 to 109. The host needs to
  know whether a URI can appear.
- **Role values, carried through bindings.** Only `AM_PROP_A11Y_ROLE` needs its
  value, and the classifier has to match the host exactly. `ui_str` strips one
  leading UTF-8 byte-order mark before testing for `chrome:`, so a mark-prefixed
  literal is a chrome role and a prefix that starts with that mark is uncertain.
  The result lives as a bit in the property mask and as a string summary on
  `MfBindVal`, because a let-bound prop vector is summarized once at binding time
  and never re-walked at the node. An unknown vector therefore keeps chrome.
- **Effects.** The walker records the kinds `make-effect` can produce, with a
  non-constant kind meaning all of them, then intersects with the declared
  capabilities. That intersection is sound because the runtime denies an effect
  whose capability the app didn't declare. A literal service prefix gets recorded
  too, and anything else records an unknown service.
- **Gestures by kind.** A tap on a button needs no recognizer while a tap on a box
  does, and the current masks can't tell those apart when an app has both.

Kind-driven features stay precise because they're keyed to the kind. A dynamic
property vector on a text node can't conjure an image view. Remote images need an
image kind and a URI that may appear, presentation follows the existing mask for
the view entry, and effects follow admitted kinds.

Values from data are where precision ends. State strings arrive from text edits,
deep-link routes, native events, effect results and migration. A property vector
built by a call or a loop keeps chrome and, if images exist, remote images. An
unreadable binding vector keeps gestures. A role or service id from state reads as
unknown. The analysis also ignores the surface profile, because the profile
belongs to the embedder's initialization call and the bench compiles its app as
wave3 while running it in a UI v1 host.

## 6. How the selection reaches every build

One Pure Alien module in `lib/touch/` owns the names, bit order and dependency
closure. It generates `AMUIKitHostFeatures.h`, the way `gen_proto_ids.aln` already
generates the protocol ids, with a `--check` mode in CI, and it generates the
matching vocabulary constants for the core: the bits, the current generation and
the full mask of every generation so far. The core needs that table to expand an
older object's mask, and it shouldn't have to include an iOS header to get it.
The vocabulary isn't iOS-specific anyway, since the analysis that produces the
mask isn't either. Generating it also keeps
the non-Alien line budget honest: the header is generated, and each phase offsets
its own non-Alien growth, the checks in Phase 1 and the gates in Phases 2 and 3.

The selection itself travels in the generated `AMTouchConfig.h`. The packaging
work that Phase 1 waits for already puts that file first in the generated module
map, where it defines `ALIEN_TOUCH_RELEASE` and `ALIEN_TOUCH_AOT_ONLY` for
importers, and this design extends the same file with the selection rather than
adding a second config. A separate importer needs both halves at once, because
a config that carried only features would still let it compile calls to
`loadBytecodeData:` and `hotReloadDiffWithBytecodeData:` on a host that has
neither, and Objective-C selector calls don't fail at link time. Where the header
lives depends on who owns the copy of the host sources, and getting this wrong
breaks builds that never asked to trim.

- A generated package has its own copy of the host, so the tool writes the config
  beside the copied `AMUIKitHost.h` in the public headers. Everyone who imports
  the package sees the same selection, which target settings can't promise.
- In-tree builds compile `ext/touch/ios/` in place, and one checkout serves
  bytecode, AOT-only, benchmark and app configurations at once. Those builds
  write the config to a generated directory that belongs to one configuration,
  and the project puts that directory on the header search path. The tool never
  writes a config inside `ext/touch/ios/`, and the generation step fails if one
  is sitting there, because Clang searches the including header's own directory
  before the search path. A CI check also keeps the file out of the repository.
- The shared package and ordinary Linux tests get no config at all.
  `AMUIKitHostFeatures.h` includes `AMTouchConfig.h` when it's present and
  defaults everything to 1 when it isn't.

An in-tree configured build also defines `ALIEN_TOUCH_HOST_FEATURES_CONFIG_REQUIRED` at
project level, or on the compiler invocation for builds that the benchmark and
SDK scripts drive directly. The features header then turns a missing config into
a compile error instead of quietly defaulting to the full host, so a target that
lost its search path fails loudly rather than disagreeing. Project-level settings
matter here, because the host, the reconciler, TouchKit, the bridge and the app
code all have to inherit the same directory.

The config states the selection plus the Release and AOT-only state of the
build that generated it, defining each macro exactly when its own configuration
has it. An in-tree Debug bytecode config therefore defines neither, while the
generated package always defines both. Nothing infers the selection from those
macros, though. `AMUIKitHost.m` and the reconciler (now `am_ios_host.als`) carry the eligibility
check instead: a
trimmed selection without `ALIEN_TOUCH_AOT_ONLY` is a compile error naming the
problem, rather than a silent override. Section 7 adds the matching check in the
linked core, since flags can still differ between translation units.

One small handshake catches the host and the reconciler disagreeing. The
generated config names the selection with an id that carries the generation and
the mask, the features header refuses a config whose id doesn't match its
feature values, and a build without a config gets the id for the full host. The
reconciler defines a symbol that carries that id in its name, and
`am_uikit_host_ops()` reads the symbol for the selection the host was compiled
with, through a volatile read or a retained anchor so `-Oz` can't optimize the
reference away. A trimmed host therefore won't link against a reconciler that was compiled full, or the other way round,
and the missing symbol says which selection each side expected. The mock and
custom C hosts don't need the symbol, since they link the reconciler without the
UIKit host.

### The benchmark

The bench builds one shared release archive and links every workload against it,
which is what per-app selection can't do. So it gains rows rather than changing
the existing ones: full, trimmed and handwritten SwiftUI for the same scenario,
side by side, with the remaining ratio stated. Each row gets its own generated
config directory and passes it with `-I`, so the full and trimmed rows can't
share a selection. The trimmed row's timed build includes analysis and the host
compile, reported as a total and broken out by stage, while the
prebuilt-archive link time stays as its own labelled row. Clean
and cached timings don't mix, and the row discloses that SwiftUI's framework is
resident in the operating system.

### The generated CLI package

`touch_cli.aln pack ios` knows the app, so it's the path that can trim. It gains
`--host-features auto|all|<list>` and `--host-feature <name>` for embedder
features, defaulting to `all`.

- With `auto`, the CLI analyzes the app, closes the dependencies and writes the
  config header into the package's public headers. `auto` covers the app only,
  and the CLI says so. The CLI writes the config on every pack, including a
  default `all` pack into a directory that already holds a trimmed package, and
  it regenerates the package manifest, the feature manifest and the bridge the
  same way, so a repack can't leave half of an older selection behind.
- The generated module map keeps `AMTouchConfig.h` first, ahead of the host,
  reconciler and features headers, so an importer sees the Release state, the
  AOT-only state and the selection before any header that depends on them.
  Section 10 imports the result for real, since the earlier copied map already
  showed how a package can look complete and still not import.
- A trimmed package also drops the static-framework and bytecode passages from
  `INTEGRATION.md`, because it's source-only and can't load bytecode, and the
  guide shouldn't walk anyone toward either.
- When native views are off, the CLI omits the SwiftUI product, target and bridge
  entirely. The bridge calls `registerNativeViewKind` unconditionally, so leaving
  it in would break every package whose app has no native views. `INTEGRATION.md`
  and `host-features.json` both record the omission.
- The manifest names what the app required, what the embedder declared, what was
  left out and which native services may appear. An explicit list that doesn't
  cover the app fails the pack with the missing features named.
- When the app may emit a standard service and nobody declared a provider, the
  CLI says so in the manifest and on the console. It doesn't add the feature,
  because the embedder may serve those services itself, and section 7 keeps
  today's default-deny receipt for a service that nobody handles.
- Trimming is only for builds that compile the host sources together with their
  callers, and the CLI checks its own output before it reports success. A
  trimmed package must carry the host as a source target, keep the config in the
  public headers and module map, and contain no binary target or archive that
  holds the host. The manifest records the package as source-only. No supported
  command emits a trimmed XCFramework or static archive, and a future prebuilt
  output mode has to refuse anything but `all`.
- The package defines release and AOT-only in every configuration, so "Debug
  stays full" isn't true here and the docs shouldn't claim it. A trimmed package
  trims in Debug too, which is the early failure section 8 wants.

### The shared package

`ext/touch/Package.swift` stays full. The host is a source target there while the
XCFrameworks carry only leaves, but a shared package still doesn't know which apps
will link it, and SwiftPM gives it no clean way to ask at tools version 5.9. It
also keeps the VM, since it serves bytecode apps. Someone who wants a trimmed host
uses the generated package, and the link check passes trivially against the full
one. Package traits are the way to revisit this if the tools version rises.

### Xcode projects

The SDK scaffold gets a config header from the CLI rather than an xcconfig, since
the header is what importers see. Its smoke script drives Clang directly, so each
run writes its config to a fresh directory for that configuration and passes it
with `-I` and the required define. Its `app_scene.als` calls `primaryScrollView`
unconditionally, so the scroll benchmark gets gated with scrolling, or Counter
won't compile. The scaffold loads bytecode by default, so trimming applies only
to its embedded-AOT configuration, and the eligibility error catches the rest.

AlienPic needs a new configuration before it can trim. Its Release defines only
`ALIEN_TOUCH_RELEASE`, links the VM and loads `alienpic.ambc`, so feature defines
there would do nothing. Phase 4 adds an AOT-only configuration with the embedded
module, declares standard effects and native views for its Swift bridge, and
measures the real app before anyone quotes a number for it. The project generates
a config directory per configuration under its derived files, full for Debug and
Release and trimmed for the AOT-only configuration, and it sets
`HEADER_SEARCH_PATHS`, with `$(inherited)` kept, and the required define for
each configuration at project level. Nothing lands in `ext/touch/ios/`, so the
three configurations and the shared package can build from the same checkout in any order.

## 7. When a feature is missing

An app that needs a feature the host doesn't have fails to build. If something
slips past anyway, it fails before the app starts.

The tool refuses an incomplete selection first, since that's the ordinary mistake
and it can name the gap. It can't catch a hand-edited config, a stale archive or
an app object built last month.

### The linker refuses a mismatched pair

An object built for selection references one symbol per required feature, named so
the error explains itself:

```text
Undefined symbols for architecture arm64:
  "_alien_touch_host_feature_remote_images_v1", referenced from:
      _app_host_feature_refs in app_ios.o
```

The host defines that symbol only when the feature is compiled in. I tested the
mechanism on the Mac because dead stripping could easily have eaten it: a plain
reference array does get stripped, while a no-dead-strip one survives in both
direct and archive links.

Four details keep this from breaking builds that never opted in.

- References are opt-in. A default app object doesn't change at all, as the
  registration section below explains, so it still links against an old full
  archive.
- The C11 array is `static`, carries the symbol prefix, and compiles only for iOS
  targets when the build asks for it. `__APPLE__` also matches macOS, where the
  bench and tests link emitted C against the core and mock without the UIKit host,
  so the guard uses the predefined iOS environment macros and stays freestanding.
- The direct ARM64 emitter keeps the atom boundaries it has today. The header
  flags stay exactly as they are, zero for a full module and
  `MH_SUBSECTIONS_VIA_SYMBOLS` only for the trivial one, because the full module
  branches between internal stubs without the cross-atom relocations that
  subsections would need. Setting the flag there would let `-dead_strip` drop
  stubs that are still live, and an existing emitter test already requires the
  flags to stay zero. The retained references get their own section instead,
  `__DATA_CONST,__alien_refs`, present only for an object built for selection.
  It holds one relocated pointer per required feature, a local symbol named from
  the prefix marks it so two modules can't collide, and `N_NO_DEAD_STRIP` in
  `n_desc` plus `S_ATTR_NO_DEAD_STRIP` on the section keep it alive.
  The C11 array uses the same section on iOS. Section 10 links a real object
  from the direct emitter with dead stripping, directly and through an archive,
  and checks that the stubs survive as well as the references.
- One macro defines every feature symbol, for custom `AMUIKitOps` hosts and mocks
  that implement the whole surface themselves.

### Registration refuses it too, with a tag an old object can't carry

The mask itself rides in the four-byte padding field at offset 28 of
`AmAotVTable`, but a word in that field can't be the proof that the mask is real.
Nothing in the public contract ever promised that `_pad` was zero, and the
unmodified runtime accepts a version 1 object with any value there, including
one that looks exactly like a valid mask requiring nothing. Opting in therefore
needs a tag outside the field.

That tag is `abi_version` 2, and it appears only on an object whose build asked
for selection. The shared core accepts version 2 next to version 1, with the
same layout in both. Version 2 defines offset 28 as the host feature word, where
bits 24 to 30 carry the vocabulary generation and the low bits are features, and
the emitters write it as `._pad` in C11 because keeping the field's name is the
smallest change of all. There's no anonymous union to break positional
initializers in the bench, and generated C that writes `._pad = 0U` keeps
compiling against the new headers. A default object stays at version 1 with zero
padding and no references, byte for byte what the emitters produce today.

The core reads the three cases like this.

- **Version 1** carries no tag, so the core ignores offset 28 entirely and
  treats the object as requiring the full host. A trimmed host refuses it rather
  than guessing, even when the trim only dropped embedder extras. That's the
  price of a simple rule, and rebuilding the app with selection on is the fix.
- **Version 2 with a known generation** requires its mask, plus every feature
  newer than the object's generation. The generation is what makes the field
  safe over time, since an older object can't have a bit for something that was
  core when it was built.
- **Version 2 with an unknown generation, generation zero or reserved bits
  set** (bit 31, or feature bits outside the current vocabulary) requires the
  full host of the vocabulary this core knows. The core
  doesn't trust low bits it can't interpret, so a newer object runs on a full
  older host only if it links at all, which it won't when it references a
  feature symbol that host doesn't define, and it doesn't run on a trimmed
  one. Refusing the trimmed case is intended, because the new bit may name code the older host has in its core or
  a capability it doesn't have at all, and the older core can't tell.

Any other `abi_version` stays `AM_ERR_INVALID`, as it is today. An unknown
version is an unknown layout, which is a different thing from a missing mask, so
even a full host shouldn't try to run it. An old host meets a version 2 object
the same way, although in practice the link fails first because the old archive
defines no feature symbols.

### The host mask is bound at construction

There's no public setter for the host mask, because a setter is something the
view controller could call and another path could forget. The reconciler is
compiled with the same config as the host, so its compiled mask is a constant,
and `am_ios_host_create_with_config_profile` binds that mask into the app it has
just created, through an internal core function that refuses a second binding.
The other two public constructors delegate to that one, so every way of making a
host binds the mask before the host exists.

That covers the ops factory too. `am_uikit_host_ops()` on its own makes no host
and registers nothing; trimmed callbacks only become a host by passing through a
constructor, and the selection symbol from section 6 means the reconciler they
reach was compiled with the same selection. The mock and custom ops get the same
treatment, which is conservative in the safe direction: a full mock linked into a
trimmed build still admits only what the selection allows, and mock tests stay
full because they compile without a config.

`AMUIKitOps` doesn't change. That struct is 136 bytes, the factories return it by
value and the constructor copies `*ops`, so appending a field would make a new
constructor read past an old caller's table before it could test anything.

The comparison itself lives in `am_app_register_aot`, where every registration
path meets, including a direct `am_app_register_aot(am_ios_host_app(h), ...)` that
walks around the reconciler. It runs before init, and a missing feature returns
`AM_ERR_UNAVAILABLE`. The core records the missing mask on the app for
`am_ios_host_missing_features` to return, the reconciler stays free of stdio, and
the Objective-C layer logs the names in `registerAotModule:`. The SDK scaffold
and AlienPic both call `am_ios_host_register_aot` directly today, so Phase 1
moves those two callers to `registerAotModule:` or they'd never print the names.
Direct C callers can query the missing mask themselves.

The linked core also enforces the AOT-only rule, rather than trusting the compile
errors in the host and reconciler. Flags can differ between translation units, so
a trimmed host can meet a core that still has the virtual machine in it.
`am_app_load_bytecode` therefore refuses dynamic code with `AM_ERR_CAP_DENIED`
whenever the bound mask is trimmed, and the common reload dispatch in
`am_reload_s.als` refuses it for plain, diff, authenticated, live and tape replay
alike. The check doesn't depend on `ALIEN_TOUCH_AOT_ONLY` reaching the core.

### Raw patches and AMBS chunks

A raw buffer can contain any kind, property or binding, and no mask describes it,
so raw input needs the features a patch can actually reach. That's exactly nine of
the fifteen: presentation, semantic chrome, images, remote images, text input,
controls, gestures, scrolling and native views. A patch can't reach physics, deep
links, host primitives or any effect layer, since effects come from a committed
app turn and the rest are embedder calls.

`ios_apply_patch_entry` refuses `am_ios_host_apply_patch`, its gated form and AMBS
chunks with `AM_IOS_ERR_UNSUPPORTED` only when one of those nine is off. Trimming
just physics and deep links leaves raw input working, which matters because
refusing it there wouldn't protect anything. Internal turns don't use these entry
points, so nothing else changes.

The compile-time side matches the run-time side exactly. `AMUIKitHost.h` declares
`applyAmbsChunk:` only when host primitives and all nine patch-reachable features
are on. `am_ios_reconciler.h` hides the three C declarations exactly when one of
the nine is off, since the C entry points don't belong to host primitives, and
the reconciler keeps its own internal declarations so the
refusal still exists for a caller who declares the functions themselves. A
supported source caller who declares host primitives but drops scrolling now gets
a compile error instead of a method that always fails.

### The ABI tag, and what other platforms see

I chose the version tag over a separate descriptor, and the deciding fact is
reachability rather than cleanliness.

- A descriptor has to be found. Nothing in the vtable points at one, and the
  symbol name depends on the prefix, so registration would need a new entry point
  that takes it explicitly. Every caller changes, and any caller that doesn't
  change bypasses the check.
- The tag and the word travel with the vtable every path already passes,
  including C11, direct ARM64, dynamic frameworks and test harnesses. The field
  is already there, while a descriptor adds a struct, a symbol and a relocation
  to every app object.
- Mixed binaries work in both directions. A default object is unchanged, a new
  host reads an old object as requiring everything, and an old host refuses a
  selection object instead of misreading it.

Android and the web share the core, so they see the vocabulary table, the version
check and the comparison, but neither binds a host mask yet. Android objects
stay at version 1
because the direct ELF emitter doesn't offer selection, and the web bridge builds
its own vtable with version 1 in `am_wasm_aot_exports.c`. With no mask bound, the
core accepts either version and compares nothing, which is why the check isn't
guarded by a platform flag: a flag that one translation unit missed would turn
the check off silently. Phase 1 records what the shared code costs Android and
the web against the budgets in section 8.

The proofs see almost nothing. The layout, size and field names don't change, and
the Lean theorem for the vtable constrains the six pointer relocation offsets
rather than offset 28 or the version. The new section's relocations aren't
covered by that theorem, so the emitter tests in section 10 carry them, and a
change that touches an extracted emitter file reruns the extraction check and the
Touch proofs.

### What the embedder's needs catch, and when

App features get the link and registration checks above. Embedder API can't use
either one in the same way, because an Objective-C selector isn't a symbol the
linker can miss, so it's worth stating plainly where each mismatch surfaces.

- **Compile time** catches the embedder's calls. Because the same config
  carries the Release and AOT-only state, it hides `loadBytecodeData:` and the
  reload selectors on hosts that don't have them, alongside the selectors a
  selection dropped, including physics, deep links, the list primitives,
  `registerNativeViewKind:`, `registerStandardNativeEffects` and
  `primaryScrollView` without scrolling, so a caller that read the config doesn't
  compile. TouchKit's adapter header adds `#error` checks for presentation,
  native views, native effects and effects. Its relative include of
  `AMUIKitHost.h` isn't a way around the config in a configured build, since the
  required define and search path sit at project level and the header fails
  without them.
- **Link time** catches app features through the reference symbols, and it
  catches a host and reconciler compiled with different selections. It doesn't
  catch a selector call, and the design shouldn't pretend otherwise.
- **Registration** catches the app's mask against the host's, for every
  constructor and every registration path. Nothing registers the embedder's
  intentions, so registration has nothing to compare for physics or deep links.

Those guarantees hold for the builds section 6 allows, where the host sources and
their callers compile together against one config and the tool checks that shape.
A prebuilt caller compiled against old headers, or code that sends selectors
through `performSelector:` and the like, is deliberately going around the public
API and stays out of scope; anyone shipping a prebuilt host or prebuilt callers
keeps the full host.

A service without a handler keeps today's behavior, because it isn't a trimming
mismatch at all. `registerStandardNativeEffects` is an opt-in call, so a full
host whose embedder never calls it already answers a Share effect with an
`AM_ERR_POLICY_DENIED` receipt for the unregistered service, and the app gets
that receipt rather than losing its pending slot. A startup check can't do much
better here, since the vtable carries feature bits rather than service names and
handlers may register before or after the app. The CLI warning at pack time is
where this gets caught early, and the manifest records which services may appear.

TouchKit's adapter also references the feature symbols it depends on, so a host
without them fails at link time even if nobody saw the header checks. TouchKit
owns its requirement set beyond that, and a CLI preset can sit on top as a convenience that a mechanical test keeps in sync. Until that
contract exists, TouchKit stays full.

### The last line

Arms don't fall through silently if something reaches them. `ui_create` returns
`AM_IOS_ERR_UNSUPPORTED` for a kind that isn't compiled in, and the reconciler
resets rather than leaving a half-built tree. A remote route without remote images
errors instead of showing a placeholder. A native effect without native effects
gets a policy-denied receipt.

## 8. Defaults, bytecode and hot reload

Everything is on unless someone asks otherwise. Trimming requires
`ALIEN_TOUCH_AOT_ONLY` to compile the host and reconciler, and the linked core
refuses dynamic code for a trimmed mask even when that flag never reached it.
Bytecode and reload builds can receive code that no analysis saw, so they keep
the full host. The reload methods, error HUD and
gesture tape already compile out under AOT-only, which means an AOT-only Debug
build can't load dynamic code either and may trim with the same selection as
Release. That's where mismatches should surface. Its source list drops
`am_reload_s.als`, `am_reload_auth_s.als` and the reload and VM leaves, since reload compiles out only under
Release and otherwise needs the VM loader that AOT-only builds omit.

The CLI default stays `all`. Flipping new packages to `auto` waits until the config
header is in, the matrix has been green for a full release cycle, trimmed
PulseFeed, AlienPic and a TouchKit app pass in the simulator, and no
missing-feature reports are open.

All-on isn't byte-identical once the checks land, and the design shouldn't claim
it is. The binding, the comparison, the feature symbols and the missing-feature
names are new code in the full host, even though behavior doesn't change and a
default app object stays byte-identical. Phase 1 therefore gets a budget rather
than an identity test:

- at most 1,024 B of `.text` and 1,024 B of metadata and constants for the full
  iOS host, measured with the replayable recipe from section 1;
- at most 512 B of code in Android and 512 B of Wasm on the web, since those
  platforms only gain the shared core checks;
- no change at all to a default app object, which the object tests check
  directly.

The identity test belongs to the gates. Each gate change in Phases 2 and 3 has to
leave the full host's `__text` identical to its own parent commit, because a gate
that removes nothing shouldn't move anything. A gate that needs a refactor first
lands the refactor as its own change, with its own measurement, so the identity
test still means something.

A release build that ships bytecode keeps the full host even when the CLI compiled
that bytecode. The virtual machine is a much larger cost than the features on
offer, so a mask in the bytecode header can wait until someone asks.

## 9. Android and the web

Android has the same shape and a better starting point, because its host is already
split across files by concern while the reconciler and host hold the dispatch. A
shrinker can remove whole classes that nothing references, which beats dead
stripping an Objective-C class, but the dispatch still references all of them and
the JNI surface keeps native entry points alive by name. The same mask would drive
it, since the analysis is target-independent and the version 2 tag and vtable
word can travel to ELF when the emitter offers selection there. But the
mechanism becomes source selection in the generated Gradle module plus shrinker
rules, and Java has no direct link check. I'd do iOS first and let the
mask settle.

The web is where this matters least and costs most. The host is a handful of ES
modules the CLI already concatenates, so dropping animation, gestures and native
modules is mechanically easy and would save real download bytes. Against that, the
browser is where people debug, the dev client needs the full surface for reload,
and gzip over the wire makes the saving smaller than on iOS where metadata
dominates. The mask fits, since the CLI that bundles is the CLI that analyzed, and
a missing module surfaces as an unresolved import.

## 10. Tests and size gates

Nothing in CI compiles this host against an Apple SDK today. The macOS job doesn't
mention Touch or UIKit, runs on `macos-15`, and the measurements here used Xcode
27.3, so the matrix is new coverage with a real cost rather than an extension of
something that exists.

### On Linux

- Fixtures with known requirements, covering each feature and the combinations the
  examples use. PulseFeed should need scrolling and nothing else.
- Hostile fixtures for every unknown: a dynamic property vector, a byte-order-mark
  role, a let-bound prop vector, a role from state, a dynamic effect kind, a
  service id built by concatenation, a tap on a box beside a tap on a button, and a
  helper nobody calls. Each asserts the feature stayed on.
- The existing native codegen parity suite, since extending `MirFeatures`
  shouldn't change a byte of generated Swift or Kotlin.
- Object checks for both emitters. A default object is byte-identical to one
  from before the change, at version 1 with zero padding and no references,
  while a selection object carries version 2, the mask at offset 28 and the
  prefixed references in their own section. The Mach-O checks also pin the header
  flags, zero for a full module, and read back the section, symbol and
  relocations. Android and web objects don't change.
- Admission tests through the reconciler and mock, with the reconciler compiled
  against a trimmed config in its own directory. They cover mock and custom ops
  through all three public constructors, direct core registration, and a core
  deliberately compiled with the virtual machine still
  in it, which must refuse bytecode and every reload form for a trimmed mask.
  Hostile metadata gets its own cases: a version 1 object whose padding looks
  like a valid mask requiring nothing, an old generation, a newer generation,
  generation zero, reserved bits and an unknown version.
- Raw input both ways. A host that dropped only physics and deep links still
  applies a patch and an AMBS chunk, while dropping any one of the nine
  patch-reachable features gets `AM_IOS_ERR_UNSUPPORTED` from a test that
  declares the C entry points itself.
- Generator drift, plus source checks that every gate names a declared feature,
  every declared feature gates something once Phase 3 completes the gates, and
  no config is checked in under `ext/touch/ios/`. The verbatim source pins in `tests/touch/leaf_s/` move with
  the gates they pin.

### On a Mac

Shared helpers mean one-off builds aren't enough. Code in one feature can use a
helper gated on two others, and then the full build, every single-off build and
the minimal host all pass while a real app fails.

- Syntax-only compiles for most of the matrix: the full host, each feature off
  alone, each feature on alone with its dependencies, and the dependency-closed
  cases that cover shared branches such as presentation without text input or
  native views.
- Full links for a few shapes: full, minimal, PulseFeed, AlienPic and TouchKit.
- Negative tests split by what's actually checkable. App features get a link
  failure that names the feature, from an object the direct emitter produced,
  and the matching positive link runs with `-dead_strip` directly and through an
  archive to prove the internal stubs and the references both survive. Embedder
  features have no app symbol, so they get a compile failure from a separate
  importing module, one per public selector, which is also the test that keeps
  the config header honest. `applyAmbsChunk:` gets both directions: hidden when
  scrolling is off, and present and working when only physics is off. The real
  ops factory goes through the legacy constructor here too, since the Linux shim
  returns an empty table that no constructor accepts. A host and
  reconciler compiled with different selections must not link, and a target with
  the required define but no config directory must not compile.
- Real imports of generated packages, from Objective-C and from Swift, with the
  SwiftUI bridge and without it. For both `all` and `auto`, a separate importer
  must fail to compile a call to `loadBytecodeData:` and a call to
  `hotReloadDiffWithBytecodeData:`, since the package host has neither. The
  same test repacks one directory from `auto` back to `all` and the other
  way, and it checks that a trimmed package holds no binary target for the
  host.
- A macOS link of emitted C against the core and mock, a custom-host link, two AOT
  modules in one binary, a default new object against an old full host, and a
  selection object refused by that old host. In-tree, the AlienPic configurations
  and the shared package build from one checkout in both orders.
- Simulator runs for representative shapes, with extra masks rotated on a schedule
  rather than in every change. Invariant leaves get cached, since they don't depend
  on the selection.

Roughly fifty host compiles at half a second each is under a minute of compiler
time, though Xcode startup will dominate. The matrix arrives in Phase 2, so
Phase 2 publishes the measured job cost. The UIKit gate has to be required for
changes under `ext/touch/ios/`, or it will rot the first time it's inconvenient.

Size budgets record `.text`, metadata and gzip for the full host, PulseFeed and the
embedder-extras-off selection, with the Xcode version pinned. They come from the
checked-in recipe after it has reproduced the full-host baseline, and the budget
file names the recipe and toolchain that produced each number, so the
spike in this design never quietly becomes a gate. Raw size gets recorded
without a budget, since page rounding makes it a poor gate, and a minor
Xcode update that shifts bytes needs an explicit rebaseline rather than a quiet
budget raise.

## 11. Phased plan

No gate becomes reachable before its check exists, which is what sets the order.

1. **Prerequisites and admission.** Land the host, mock and packaging changes
   already in flight for `ext/touch/ios/`, then remeasure. Add the generated
   vocabulary, the config header mechanism with its required define and selection
   symbol, the analyzer additions, the version 2 tag and mask, binding at
   construction, the core registration and dynamic-code checks, opt-in link
   references in their own section, raw-input refusal, TouchKit's header checks,
   the two direct registration callers, and the replayable sizing recipe. The
   host still compiles everything, so the checks only fail in tests that ask them
   to, and the phase has to fit the budgets in section 8. The analyzer work can
   start in parallel, since it doesn't touch the host.
2. **Embedder gates.** Physics, host primitives, deep links and standard effects,
   with their negative compile tests and the macOS matrix, whose measured cost
   this phase publishes. That's the largest saving and it needs no analysis.
3. **App gates.** Presentation, images, remote images, native views, chrome, text
   input, scrolling, controls, gestures and the effect layers, in rough order of
   size, each with its link-failure test.
4. **Build paths.** The CLI options and manifest, the generated module map, the
   bridge omission, the bench rows with honest timing, the SDK config and its
   gated scroll benchmark, and AlienPic's AOT-only configuration. Real AlienPic
   gets measured here.
5. **Follow-ups.** Leaf atoms, the reconciler's list machinery, Android and the
   web. Each is its own argument.

The mock stays full-featured throughout, because a test double that trimmed itself
would stop being an oracle. Gates can be staged inert inside a phase if that makes
a change reviewable, but a preset that turns one off ships with its checks or not
at all.

## 12. Alternatives

**Link-time optimization.** It's real, at 13,140 B of `.text` over the release
archive, and it leaves every feature in place because the class list still roots
the methods. Metadata barely moves and the timed release link gets about six times
slower. The two compose well, but LTO alone doesn't answer the question.

**Dead stripping categories.** I tested this rather than arguing from memory. A
category in a static archive does get dropped when nothing references the member,
and `-ObjC`, which plenty of projects use, brings it back dead stripping or not.
Worse, dispatch reaches feature code through selectors, so a dropped category
becomes an unrecognized selector instead of a build failure.

**Separate objects with explicit references.** The strongest alternative, and it
fails on the shape of the code. The expensive parts are arms inside `ui_str`,
`ui_i32`, `ui_bind`, `ui_create` and `applyFrame`, plus properties and protocol
declarations on shared classes. Pulling those apart means a dispatch table per
property and per kind, which costs code, indirects the hot path and still leaves
the ivars behind. Gates are uglier to read and they remove the arms completely.

**Generating the host per app.** The ejectors already generate Swift and Kotlin from
the same analysis, so this isn't far-fetched. It's a much larger commitment, and it
would fork the host into a template nobody can debug in Xcode.

**Shrinking the engine or the leaves.** The runtime, layout and reconciliation are
bigger than any feature here, but every app needs them and they're shared and
proved. Function sections for Typed Alien-S would fix the leaf atoms properly, and
the compiler currently refuses that flag for those targets. Both are worth doing on
their own merits, and these numbers don't assume either.

## 13. What's settled

Review settled the open questions, so they're decisions in the text above rather
than options here. Property animation stays core, host primitives stay one bit,
the CLI default stays `all` with stated exit criteria, AOT-only Debug may trim
while reload and bytecode stay full, TouchKit owns its requirement set, and the
bench shows full, trimmed and SwiftUI side by side.

Two calls took longer, and both went the way that costs the least later.

- The mask deserves a version tag, even though the padding field was tempting.
  A version 1 object can carry any word at offset 28, so no encoding inside the
  field can tell an opted-in object from an old one. Version 2 only on objects
  that asked for selection keeps default objects unchanged, which is most of
  what the padding field was supposed to buy.
- `native-effects` stays separate from `effects`. The compiler can derive the
  boundary from a declared capability, merging would cost a timer-only app about
  1,600 B of content, and the saving on the other side is one bit and two matrix
  builds.

What's left isn't a design question so much as evidence. The spike measured
PulseFeed on one Mac, and the gates, the import tests and a real AlienPic build
haven't happened yet, which is why every phase above carries the measurement it
needs before its numbers become budgets.
