# 001 · Retain isolated providers and revise reinstall handling

**Proposed decision for [#12](https://github.com/alexlewiscode/covedock/issues/12).** Proceed with the Dock engine behind a replaceable provider interface. Keep ExtensionFoundation, host-rendered snapshots and XPC. Hold public distribution and SDK commitments until the lifecycle tests below pass.

## Evidence

Apple silicon, macOS 26.5, Xcode 26.6. These are development builds signed by the same team.

| Scenario | Result and evidence |
| --- | --- |
| Discovery | [#6](https://github.com/alexlewiscode/covedock/issues/6) recorded zero, one and zero identities on the development account. Fresh-account results are outstanding. |
| Nonactivation | [#7](https://github.com/alexlewiscode/covedock/issues/7) passed both AppKit input and physical typing checks. |
| Transport and failure | [#64](https://github.com/alexlewiscode/covedock/pull/64) verified different PIDs, a changed timestamp, malformed data rejection and stale UI after interruption. |
| Idle work | The [Time Profiler run](../../Prototypes/Discovery/README.md#evidence-on-macos-265-xcode-266) lasted 8.75 seconds. Launch, request and callback counters stayed at 2, 5 and 5 for five seconds. Relaunch made zero requests to start the clock. The raw trace stays local. These results do not prove immediate memory reclamation. |
| Removal | [Removal procedure](../../Prototypes/Discovery/README.md#provider-removal) reproduced a Swift actor assertion on XPC failure. A sendable handler now forwards the failure to the main actor. With the deadline in place host 35931 accepted only its first reply. A separate probe had no enabled identities, but the original host still counted one. |
| Reinstall | [#11](https://github.com/alexlewiscode/covedock/issues/11) found one registered provider and a fresh host 35954 displayed a reply from clock 35956. Reusing an old identity previously failed with ExtensionKit code 2 and underlying Cocoa 4099. |

## Release gates

- Repeat discovery on a fresh standard account. Test separately signed third-party providers, notarisation, Gatekeeper and the installed location before promising distribution support. Ship optional extensions inside containing apps.
- Reconcile registration changes without relying on process restart. Treat cached identities as hints, reject duplicates and discard late replies. Verify replacement in a continuously running host, including when a provider disappears while idle.
- Keep the registered clock optional. The timeout bounds one outstanding request. It cannot detect every removal. Do not retry disabled providers.
- Recheck the generated extension point after build changes and validate resource use on representative hardware. Revisit this decision if independent distribution or reliable revocation fails.
