# The iOS UIKit Host in Typed Alien-S

## At a glance

- **Language:** Typed Alien-S (`.als`), one module in many files, without a runtime. Hosted Alien worked too, but the host would have
  been about 5 times larger than in Objective-C.
- **Size:** the linked arm64 release host has 122 KB of code and data. A signed release app with the C engine and one app is 549,654 bytes, against
  523,902 with the Objective-C host: 25.8 KB or 5% more. Hosted Alien was measured at about 620 KB for the host.
- **Speed:** a scroll step sends 9 messages instead of 15. In the SDK app's scroll benchmark on the simulator both hosts take about 0.6 ms for a
  turn, engine included, and differ by less than the runs do. An animation tick takes 0.81 times the Objective-C time (x86-64 Linux).
- **State:** complete. `AMUIKitHost.m` is a shell of 64 lines. On Linux the host passes with a fault at every message and allocation, and whole
  pages and five apps give the same text as the Objective-C host. In real UIKit, iPhone 17 Pro simulator, iOS 26.2, the view trees of the five apps
  are the same too, also after taps. No physical device yet.
- **It needs the Alien-S C ABI of `9d8c34e153` (S3-1a)**, for typed function pointers and `extern-c`. The host also avoids C calls that return a struct of more than 16 bytes: S3-1a calls no function that returns a larger struct. It reads such results with a kept `NSInvocation`, which copies results of Objective-C methods, 16-byte ones such as `CGPoint` included, rather than using a return register.
- **Safety is the price.** Hosted code logs a mistake and goes on. A trap in `.als` ends the user's app. Hence the rules below.

## Files

All are in `ext/touch/ios/host/`. A native `.als` build has no imports, so `join_host.aln` puts the files into one source. Every build list
calls that script, never its own list of files. Names are global in the joined source.

- `host_layout`: the records as structs. `host_c`: every C function, one signature each. `host_table`: selectors, classes, constants.
- `host_rt`: messages, method tables, strings, log lines, `with-data`, `send-super`.
- `host_block`: contexts, `later`, `main-or-later`, blocks. `host_geom`: every struct that UIKit returns, and the transform.
- `host_state`: the state of a controller, `host-hold`, `color`, `unused-like`. `host_node`: nodes, children, registry, view to node.
- `host_ops`: C arguments to checked nodes, and the two public functions. `host_attach`: `am_uikit_host_attach_class`, which the shell calls.
- `host_symbols`: addresses of C variables, an object of its own because `--verify-ir` rejects `extern-data`.
- `host_dev`: hot reload, gesture tapes and the error label, in the object `uikit_host_dev.o` with its own copy of the leaves that it uses.
  Only the shell of a debug build names its one function, so one archive serves every configuration.

`AMUIKitHost.m` is a shell without logic: the class with `void *_alien`, the `@try` wrappers, the list of functions that some builds leave out, and
the start. That one passes the image's own class, so two copies of the library in one process work. `am_uikit_host_start` is a hidden symbol and
the link anchor of an Alien app, so a build that joins objects with `ld -r` needs `-keep_private_externs`.

## Data model

- **Table and state:** `Host` is one struct. Its first part is the message table: one per process, filled before `main()`. A state is a copy
  of the table and then the fields of one controller. It replaces the instance variables, and `_alien` points to it from init to dealloc.
- **Node:** 784 bytes, with a reference count: one for the registry and one for the parent's child list, as ARC had it. A node knows its
  host (`host-of`), so a function takes the node alone.
- **Selectors:** all 323 that the Objective-C host sends are fields of `Host`, such as `(field-get Host set_alpha s)`. So are the 57 classes.
  A part that needs another one adds it at the end of the list, in `host_layout` and `host_table`; the test compares the two.
- **Ownership:** a field that holds an object owns it. Assign with `(c_store (ptr-field Node label n) o)`. An `alloc`, `new` or `copy` result
  and every string of `host_rt` is yours: release it. Any other result is borrowed until the pool drains.
- **Later work** carries a context: a weak controller, seven words, three owned objects and a cancel flag. Its function releases the
  controller and then the context. A block captures one context and nothing else.

## Rules for builders

1. **Test every record.** Objective-C ignored nil, and `field-get` on a null record ends the app. `find-node`, `find-serial`, `kid`, `state-of`,
   `node-new`, `host-of` after app code, and every pointer parameter from C can be null. A message to object 0 is still harmless.
2. **Give failures a result.** `calloc`, `realloc`, `c_block_copy`, `context-new`, `c_string` and class creation can answer 0. An operation then
   returns -7 for memory or -1, with the tree unchanged. Never go on with half a result.
3. **Mask narrow arguments and results** as soon as they arrive: `(bit-and x 4294967295)` for u32, `(sar (shl x 32) 32)` for int, `(bit-and x 255)`
   for BOOL, 65535 for u16. A u32 or i32 argument of an `extern-c` outside its range traps.
4. **An object or address is not a signed number.** iOS sets bit 63 in many objects, such as short strings, so an i64 can be negative. Compare it with
   `=` only, test for null with `(= o 0)`, and never return an address or a negative error in one value.
5. **Type every pointer** into our own memory, and pass bytes as `(slice u8)`. Raw i64 is for Objective-C objects, blocks, selectors and opaque
   handles. The compiler rejects a call with two typed pointers of unknown origin if one is writable; then the second goes as i64, and a
   comment says that this is why.
6. **Check indexes that come from outside.** `field-at` traps outside its array. `prop` and `handler` answer 0 instead.
7. **Never keep a node address across later work.** Keep id and serial, and ask `find-serial` on the main thread.
8. **Hold what you use after app code.** An operation already holds its node and the controller. Any other function that uses a node after a
   message that can run app code takes `node-retain` and `node-release`, and `host-hold` and `let-go` for the state. A method of the controller
   holds it before its first message. The `loose` cases of `part_d_probe.aln` let go of the controller after each message in turn.
9. **App blocks run through `c_try_create`, `c_try_update`, `c_try_destroy` and `c_try_effect` only.** No exception may cross an Alien frame: it
   ends the app. Avoid calls that throw, such as an index outside an NSArray or nil in a dictionary.
10. **No cycle of calls.** The compiler rejects one, and counts a `leaf-addr` as a call. Walk trees with a list, and let work that schedules itself
   again read its own address from the part's table with `call-word`.
11. **C functions are declared in `host_c.als` only.** Functions that some builds lack come from the shell's list: `Optional` in `host_control.als`.
12. **A write that does not animate builds no block and allocates nothing.** Ask for `animation_keys` only when the answer matters.
13. **Run the fault runs of [Testing](#testing) for your part** before you call it done. Edit only your own files, your probe, and the shared lists above.

Things that cost time in the first part:

- A compile error names no place. `join_host.aln where <compiler> /tmp/x.als` names the definition in about 15 seconds.
- `--verify-ir` is required on arm64. It follows a stack buffer into another leaf only if that leaf writes to constant places, and it refuses a
  constant as an argument of a leaf that also stores through another one. Then use the constant in the leaf itself.
- `field-get` of an `f64` field gives bits. Use `(ptr-load-f64 (ptr-field Node frame_x n) 0)`.
- `field-at` takes a parameter, not a local. A string literal has no escape for a zero byte.

## Struct results

A leaf receives one register, and S3-1a calls no function that returns a larger struct. So `host_geom` reads every struct with a kept `NSInvocation`, two messages for each read, and nothing outside that
file knows it. A read takes about 160 ns on the simulator, and one with arguments, such as `locationInView:`, about 4 us, since it builds its
invocation each time. The scroll step has 4 reads, 0.7 us of a frame of 8.3 ms, and a pan event 3 of the slow kind, 13 us. So no path needs struct
results from the compiler now.

A view's getter can run app code that reads a struct again, in this controller or another. So a read takes the kept invocation out of the
process table and puts it back at the end, and a read inside a read makes one of its own.

## The four parts

The line numbers are those of the Objective-C host before the switch: `H` is AMUIKitHost.m, `C` HostChrome.h, `P` HostPresent.h.

- **Part A, tree (428 lines):** `host_tree` H 458-518, 547-635, 651-710. `host_frame` C 335-355, H 636-650. `host_access` H 326-345, 519-545,
  1583-1593. `host_native` H 105-110, 347-388, 1003-1012, 1137-1143. `host_bind` H 1022-1080.
- **Part B, properties and images (503 lines):** `host_props` H 727-812, 917-1021. `host_visual` H 390-438. `host_text` H 308-320, 711-726,
  1276-1280. `host_font` C 16-43, H 99-103. `host_image` C 45-128, H 259-270, 440-445, 813-916, 946-984.
- **Part C, chrome and presentation (491 lines):** `host_tint` C 130-187, 283-286. `host_chrome` C 189-282, 288-333. `host_present` P 4-254,
  H 446-457, 1550-1575.
- **Part D, controller, effects, input and scrolling (554 lines):** `host_control` H 1084-1136, 1281-1296, 1373-1425, 1578-1597. `host_effects`
  H 1144-1275. `host_input` H 1427-1514. `host_dev` H 1289-1293, 1297-1372. `host_scroll` P 255-335, H 1515-1549.

Calls go one way: tree, props and present use frame; frame uses chrome; chrome uses image; image uses tint and access. Calls to the controller that
a subclass may override (`dispatchCommittedEffects`, `sendViewportRequestReset:`, `activeInstanceId`) stay messages.

Where the parts meet, each with a test in `joint_probe.aln` and a planted fault:

- `host_props` calls `host_present_transition` for `AM_PROP_NAV_TRANSITION`.
- `on-viewport` calls `host_present_layout` with the safe area, before it tells the engine, so the stock Back bar follows a turn of the phone.
- A property that sets a hosted view's label or config stores it first and then calls `host_native`, which can answer -7.

## Threads

- Main thread only: states, nodes, struct reads and the shared cells, except the photo cache. Two threads may each make their first controller.
- A note, a memory warning and the physics methods can come on any thread. Off the main thread they do nothing.
- The last reference to a controller can drop on any thread. The display link, the engine and the views then end in a later turn of the main one.
- A text that the app gives on another thread is copied before the hop.
- The setters of allowed hosts and services and the registrations have no check. To drop such a call silently could leave a wider permission in
  force than the app believes. The headers say main thread only.
- Off the main thread, use the context's own words and objects, and `table` for selectors and classes. Image sizes come from `c_image_width`,
  since a struct read uses the state's buffer. Every result returns through `later` and `find-serial`.
- An image that the cache or the asset catalog has is shown at once, on the main thread. Only files and downloads wait for a worker.

## Startup

- **When the methods come:** in `+load` of the class. The runtime runs that before `+load` of its categories and subclasses, so code there finds
  every method and can wrap it. `+initialize` starts the host too, for another class whose `+load` runs even earlier: the first message to
  the class triggers it. A second start does nothing. TouchKit does the same for its class. Another thread that sends the class its first message during `+load` waits for a lock, that of
  `@synchronized`, until the methods are there.
- **A category** that defines a method of the host wins, as it did over the Objective-C class, and the host adds the rest.
- **What is left:** a `+load` of a class that the linker places before the host, and that adds a method to `AMUIKitViewController` without sending
  the class a message, only through `objc_getClass`, keeps its method, and the host's own is not there to wrap. Send `[AMUIKitViewController class]`
  first.
- The engine calls the operations with the state as context. An app that has the table from `am_uikit_host_ops` gives the controller, as before.
  `op-state` tells them apart by the first word: `objc_msgSend` in a state, the class in a controller.
- `am_uikit_host_ops` and `am_uikit_build_transform` return their structs through `c-struct`. Nothing in the tree calls them. Keeping them costs
  1,004 bytes of code.

## Differences from the Objective-C host

- **Sheets:** a native sheet follows the page's light or dark style. Stacked sheets close together. UIKit takes a sheet down in a later turn and
  refuses new ones until then, so a new sheet waits for that; it never showed before.
- **Back bar:** it lies below the top safe area, its body below it, and both follow a turn. Without a top inset, as in landscape, the page
  starts below the bar and scrolls. It used to stay under the bar.
- **Failures:** an exception from an effect handler answers `AM_ERR_DISPATCH_FAILED`, and a presentation that throws fails its turn. Both ended the
  process. A sheet that had to wait and then throws counts as swiped away. Without memory an operation answers `AM_ERR_OOM` with the tree unchanged, and init answers nil.
- **Threads:** off the main thread a viewport answers `AM_ERR_THREAD`, and callbacks do nothing. A physics start gives an invalid handle
  (slot 0xFFFF, generation 0, as a word 65535)
  there, and the other physics methods change nothing. The first answer to an effect counts.
- **Tree:** invalid places, cycles, a child that has a parent or is the root, and a hosted view that contains its node are refused.
- **Sharing:** the share sheet comes up on top of what the controller shows. If it does not come up, the effect fails at once with -31. It used
  to stay open for ever. UIKit shows a share sheet in a later turn, tells nothing of it until then, and drops a second one without a word. So the
  window has a mark while a share is open, and a second share fails with -31. UIKit never calls the completion of a sheet that its presenter takes
  down, but frees it: the context in it then answers -30 in the next turn.
- **Memory warnings:** they empty the caches of photos and symbols.
- **Private methods:** `onAnimDisplayLink:`, `dispatchBatch:` and other methods that no header declared are gone.
- **Blocks:** the blocks that apps get carry no type signature, which only introspection such as `NSMethodSignature` reads. Calls do not need it.
- **Fewer messages:** an unchanged opacity, color, radius or frame is not written again. A push without a transition does not lay out at once, and
  an image view that never had a picture gets no nil.

## Cost budget

Messages for each call, on the same counting runtime as the Objective-C functions:

- New background: Objective-C 15, here 1. Opacity 19 and 2. Radius 16 and 2. New frame 25 and 6. Repeated property or frame 6 and 0.
- The first radius of a node takes 3: the layer, the radius and the curve. Objective-C writes the curve with every radius. A new or pooled layer has the
  default curve, so one write is needed, and doing it when the view is made would cost 2 messages for each view, with or without a radius.
- Scroll step 15 and 9. Physics tick with 8 values 37 and 12, in 1.80 us and 1.46 us.

`cost_ops.als` holds the property, frame and scroll paths as reference code, and `cost_probe.aln` fails if one sends another message.

## Testing

- `tests/touch/ios_host/test_ios_host.aln` links each probe with the shipped files, the real C engine and a generic Objective-C double.
- **The double is hostile on purpose.** Its objects are handles with bit 63 set. Each block of the host's memory ends at a closed page, and a freed
  one stays closed, so an overrun or a use after free ends the process.
- **Fault runs:** a probe named `fault_...` runs again for each message and each allocation of its steps, in a process of its own, with one fault at that
  place: `nil`, the message answers 0; `alloc`, the allocation fails; `clear`, every node is freed; `gone`, the controller is let go. None may end
  with a signal or use a freed object. Write one for your part after `fault_probe.aln`, and add it to `probes` in the test.
- A failure prints its place, such as `HOST_FAULT=clear:27`. Run the probe's executable with that in the environment to repeat it.
- `k/arm` fails one message or allocation from a normal probe, to check the answer.
- `HOST_ONLY=anim_probe` runs one probe with its planted faults.
- **Part C was compared with the Objective-C host.** `chrome_present_cases.aln` prints every view, layer, sheet and animation after each step. The same
  file ran on `AMUIKitHost.m`, compiled for Linux against the same double. `chrome_present_expected.aln` has the text and names the four differences.
  `HOST_CASE=text` prints it again.
- Probes named `part_b_...`, and `fault_b`, send the calls into other parts to leaves that only note them (`part_b_leaves.als`), so they stay the same
  while those parts change. In them, workers run when the probe says so, with the memory of every node and state closed.
- `part_b_trace_probe.aln` compares properties, text, images and measurement with `AMUIKitHost.m`: `part_b_trace.aln` has what that host, compiled for
  Linux, told the same double for the same steps. `HOST_CASE=random:7` prints the text of a run. Do not record it from the new host.
- Probes are hosted Alien. They reach records and leaves through `host_api.aln` and `probe_leaves.als`. Add a line to both for a leaf of your part, a
  probe, and planted faults.
- `kept_probe` and `kept_faults` have the checks and the planted faults of the suite that ran the Objective-C host on Linux until it was deleted.
- **Whole pages:** `joint_probe` tells a story through all parts and 24 random runs, and `joint_expected.aln` has the numbers of the Objective-C host.
  `live_probe` runs real apps on the real engine, and `fault_joint` is the fault run of the whole host.
- `HOST_PART=probes` runs the probes, `HOST_PART=1/8` to `8/8` an eighth of the planted faults each. Together they are nine shards of
  `run_touch_tests.aln`.
- **The double takes only what it knows.** A wrong getter name passed it and ended real apps, so check a new selector against UIKit's headers.
- `am_anim_hero_eval` returns 24 bytes by value, so `hero-eval` repeats its arithmetic. It equals C bit for bit in 2,000 cases, except that arm64 C
  may fuse a multiply and an add.
