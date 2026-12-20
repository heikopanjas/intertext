# Editor foundation and IPC hand-off

Recorded: 2026-10-14, Europe/Berlin, at version 0.4.0. Repository state updated: 2026-12-02,
version 0.5.0.

This document captures the session's findings so work can resume without repeating the
research. Platform and dependency observations are dated evidence, not support guarantees.
Recheck the pinned dependencies before making an implementation decision. The architecture
source of truth remains [intertext_software_design.md](intertext_software_design.md); repository
conventions remain in [AGENTS.md](../AGENTS.md).

**Update 2026-12-03: Linux and Windows are postponed.** macOS is the only target until the
typography requirements are met there; the maintainer doubts they can be met easily on other
platforms. The terminal proof stays, on macOS only. The transport evaluation is postponed and
the engine runs in-process, but session contracts stay asynchronous and serializable. Engine
targets stay free of Apple-only frameworks. The Linux, Windows, SwiftNIO, and transport
findings below are kept for when that work resumes; they are not current plans. See
"Platform scope" in [intertext_software_design.md](intertext_software_design.md).

**Update 2026-12-03, later: Intertext is headless.** The terminal and graphical frontends are
dropped, which replaces the "terminal proof stays" note above. Editors built on Intertext live
outside this repository, so Intertext never chooses a GUI toolkit. Milestone 5 is removed;
style resolution yields platform-neutral values with no `AttributedString` conversion.
Everything below about frontends, terminals, AppKit/TextKit, and GUI toolkits now describes
work for frontend authors, not for Intertext.

## Goal and user priorities

Intertext should become a reusable foundation for terminal and graphical editors, covering
org-mode, Markdown, verbatim general text, and standalone source code. The user wants Linux
and Windows considered alongside macOS, is open to C, C++, or Rust if warranted, and doubts
that SwiftNIO is a dependable Windows foundation today.

A separate backend process is under consideration. Future cross-machine communication must
remain possible, and performance is a primary selection criterion. gRPC was proposed for
these reasons; it has not been chosen. Alternative IPC mechanisms are welcome. Shared memory
is interesting as a local optimization, provided the same service can work across machines.

## Repository state

- All planning work from the hand-off is committed: the text/code architecture in `28dac2e`,
  and the shared editor plan, service/transport proposal, and this document in `e8b2a2e`.
  Nothing from the hand-off session remains pending.
- Since then, the project was renamed from RedBook to Squid (v0.5.0) and then to Intertext (v0.16.0), `Scripts/coverage.sh`
  was adapted to the per-target test bundles of Swift 6.4, and the repository was published
  at `github.com/heikopanjas/intertext` with `develop` as the working branch and `main` reserved
  for releases.
- Still open: no editor implementation or transport dependency exists yet. CI runs on macOS
  only. Integrating native Windows requirements into the milestones is postponed together
  with Linux and Windows (see the update above).

## What exists and what is missing

Earlier repository inspection found a sound separation between format syntax, normalized
meaning, and style data. The engine is UI-independent, but it is not yet an interactive
editing engine. `Sources/IntertextEditor/EditorModel.swift` is a data projection holding a
document, style rules, index, and quoted references. Style, index, and reference models are
not equivalent to implemented resolution and update services.

Crucial missing capabilities are:

1. Authoritative editable source storage, immutable snapshots, document identity, and revisions.
2. Atomic transactions, undo/redo, logical selections, and multiple independent views.
3. Source-to-presentation mappings and revision-aware analysis orchestration.
4. Style resolution, presentation updates, and frontend adapters for input and layout.
5. Host services for load/save, dirty state, external changes, indexes, and references.

The existing parsers perform batch analysis. Syntax trees retain exact source, while semantic
normalization removes syntax and normalizes line endings. A semantic string cannot reconstruct
the original editing location reliably. Rendered editing therefore needs explicit origin maps;
local edits must not regenerate the entire source from the normalized document.

The committed text/code extension consists of five architecture targets:

- Shared source identity, URI, format/language identity, exact text, and revision.
- Verbatim text and whole-file code projections, with analysis represented as annotations.
- Optional `IntertextLSP`, isolated from the core, for caller-configured language servers.
- Checked conversion between source byte offsets and negotiated external position encodings.
- Revision-associated analysis and a separate policy for durable reference identity.

No universal AST for every programming language is proposed. Initial code analysis uses LSP
symbols, semantic tokens, and diagnostics; editing must remain usable without a language server.

## Proposed architecture and boundaries

Keep the engine callable in-process. Add process/network transport above the engine rather
than embedding a networking runtime into its core models.

The document session owns authoritative source, revision, serialized mutations, and history.
Each view has independent selection, viewport, folds, and presentation mode. Frontends handle
key bindings, platform input, composition display, wrapping, hit testing, and rendering.
Terminal cells and graphical glyph positions are distinct from source coordinates.

The main plan proposes `IntertextText` for indexed storage and coordinate conversion,
`IntertextPresentation` for mapped content/styles, and optional `IntertextLSP` for external
analysis. These targets do not exist yet. A balanced piece tree with cached byte/UTF-16/line
metrics is a proposed storage design, subject to correctness and performance validation.

For a separate backend, use an asynchronous, versioned service contract containing:

- Protocol negotiation, backend/workspace identity, session IDs, and document IDs.
- Snapshot/range reads, edit transactions with expected revisions, and acknowledgements.
- Incremental source updates and revision-associated analysis/presentation subscriptions.
- Request IDs for response correlation and separate transaction IDs for duplicate detection.
- Explicit stale-revision handling, reconnect, backend restart, and snapshot resynchronization.

Frontends need renderable local state and pending-edit reconciliation. Scrolling, hit testing,
and repaint cannot depend on a synchronous network call. Network latency still affects the
authoritative acknowledgement even when local interaction gives immediate feedback.

For remote sessions, the backend workspace owns files, document URI interpretation, saving,
and language-server configuration. Define authentication and encrypted connections for remote
deployment. Distinguish acknowledged edits from durably persisted edits. One remote backend
with multiple views does not by itself provide collaborative conflict merging or a CRDT.

## Language and platform findings

Swift has official Linux and Windows distributions; Linux alone is not a reason to rewrite
this engine. Foundation compatibility and every concrete dependency still need validation.
Keep Swift as the proposed starting point and use native build/runtime evidence to decide
whether adapters, a small foreign-language transport component, or a broader migration is
justified. See the official [Linux](https://www.swift.org/install/linux/) and
[Windows](https://www.swift.org/install/windows/) installation guidance.

| Platform | Validation and adapter work to plan |
|---|---|
| macOS | Preserve the engine's macOS 14 minimum; validate any dependency with a higher deployment requirement. Use AppKit/TextKit 2 for the proposed graphical proof. |
| Linux | Native debug tests, release builds, coverage tooling, executable consumption, file/process behavior, and terminal integration. Add arm64 only after separate validation. Linux GUI remains a later toolkit decision. |
| Windows | Native Swift build/test and runtime jobs, Windows paths/URIs, file semantics, process/pipes, networking, console input/output, resize, and cleanup. WSL does not establish native Windows support. GUI toolkit selection remains open. |

`Scripts/coverage.sh` currently assumes macOS tooling and an XCTest bundle. Cross-platform
coverage needs matching platform binaries and LLVM tools. Windows terminal work needs a
Windows console adapter; ConPTY is relevant for pseudoterminal integration/testing, rather
than being a replacement for the shared editor engine.

The [Static Linux SDK](https://www.swift.org/documentation/articles/static-linux-getting-started.html)
can support later executable packaging, but requires a matching open-source toolchain and
statically available native dependencies, and does not support dynamic loading. It does not
automatically package graphical toolkits or language servers.

Rust offers strong portability and ownership tooling; C++ may be attractive for a selected
native UI/library stack; C suits narrow platform/FFI boundaries. These are alternatives to
evaluate against actual requirements, not measured performance winners. A separate transport
process can use a different language without rewriting Intertext's document engine.

Validation limits: no native Linux or Windows engine builds or IPC benchmarks ran in this
discussion. The macOS host reported Swift 6.2.4; Docker/Podman were unavailable. An attempted
SDK listing failed on cache permissions and is not evidence of SDK compatibility.

## SwiftNIO: dated Linux and Windows assessment

The review inspected SwiftNIO **2.104.0**, released 2026-10-06, commit
`6db9d9abd92ad7399b8a564cafbb87d3507245fa`, plus upstream CI and recent Windows work.
Linux is the more established deployment target. Windows support has improved substantially,
but the reviewed implementation still had gaps relevant to IPC and lifecycle reliability.
This was a source/CI assessment, not a native throughput or latency benchmark.

- Linux uses epoll by default; an optional io_uring path exists. Windows uses WSAPoll rather
  than IOCP, with descriptor-array scanning. That is a scaling concern to measure, not proof
  that a small number of editor connections will be slow.
- Windows wakeup uses a socket-pair emulation involving AF_UNIX internally. This does not
  establish support for every public local-socket channel API.
- Pipe bootstrap paths were unsupported on Windows, and Windows `NIOFS` implementations
  included fatal-error stubs. Those gaps do not imply every TCP-only application will fail.
- A socket test for immediate server closure was skipped on Windows because reset handling
  could leak a promise. Reconnect and abrupt-close behavior deserve explicit prototype tests.

Sources: [release](https://github.com/apple/swift-nio/releases/tag/2.104.0),
[Windows selector](https://github.com/apple/swift-nio/blob/2.104.0/Sources/NIOPosix/SelectorWSAPoll.swift),
[bootstrap](https://github.com/apple/swift-nio/blob/2.104.0/Sources/NIOPosix/Bootstrap.swift),
[filesystem stubs](https://github.com/apple/swift-nio/blob/2.104.0/Sources/NIOFS/Internal/System%20Calls/SystemPackage%2BWindows.swift),
[socket tests](https://github.com/apple/swift-nio/blob/2.104.0/Tests/NIOPosixTests/SocketChannelTest.swift).

Upstream Windows test CI was enabled; the reviewed workflow had newer toolchain/nightly
jobs. Benchmark CI still lacked Windows coverage. Older reports of event-loop metric failures
should not be repeated as current findings: later work corrected them, and the inspected
metrics tests were not skipped. The README alone understated recent Windows progress.
See [Windows enablement](https://github.com/apple/swift-nio/releases/tag/2.102.0),
[metrics correction](https://github.com/apple/swift-nio/pull/3687), and upstream
[workflows](https://github.com/apple/swift-nio/tree/main/.github/workflows).

Recommendation from the discussion: keep SwiftNIO as an evaluation candidate, but do not make
it mandatory for Windows IPC before native testing. Separate gRPC the protocol from the chosen
runtime. The reviewed gRPC Swift 2 packages also declared macOS 15 availability, which needs
reconciliation with Intertext's macOS 14 minimum. Verify exact package/toolchain versions before
pinning them: [gRPC Swift](https://github.com/grpc/grpc-swift-2/blob/main/Package.swift),
[NIO HTTP/2 transport](https://github.com/grpc/grpc-swift-nio-transport/blob/main/Package.swift).

## IPC alternatives and benchmark shortlist

Transport, message encoding, and service semantics are separate choices. Protobuf does not
require gRPC; local pipes do not define the request/response protocol by themselves.

| Mechanism | What the discussion established |
|---|---|
| stdio with JSON-RPC | Simple parent/child integration and familiar request IDs/notifications. Needs explicit message framing and separate logging; multi-client attachment and remote deployment need additional arrangements. |
| Unix-domain sockets / Windows named pipes | Useful local transports for a persistent backend. Require platform adapters; a portable service contract can also run over TCP. |
| TCP or WebSocket | Cross-machine-capable transports. A binary TCP protocol needs explicit framing; WebSocket already supplies message framing. Both still need session semantics and lifecycle handling. |
| gRPC + Protobuf | Typed services, streaming, and established RPC tooling. Runtime portability, deployment requirements, queueing, and overhead must be tested. |
| NNG | Messaging abstraction with local and network transports. Its IPC transport uses Unix sockets on POSIX and named pipes on Windows; this does not make it a shared-memory transport. |
| Zenoh + optional shared memory | Candidate for network delivery with a local shared-memory payload path. Validate binding/FFI complexity, platform support, and the exact feature/API stability. |
| Fast DDS | Offers shared-memory and TCP transports, but brings DDS discovery/QoS and a larger integration surface. It was discussed, not shortlisted for the first editor comparison. |

References: [JSON-RPC](https://www.jsonrpc.org/specification),
[NNG IPC](https://nng.nanomsg.org/man/v1.10.0/nng_ipc.7.html),
[gRPC performance guidance](https://grpc.io/docs/guides/performance/),
[Fast DDS shared memory](https://fast-dds.docs.eprosima.com/en/stable/fastdds/transport/shared_memory/shared_memory.html).

The proposed first comparison has three candidates: **gRPC/Protobuf, framed TCP/Protobuf,
and Zenoh with optional shared memory**. None is selected or implemented.

### What framed TCP/Protobuf means

TCP supplies an ordered byte stream, not application-message boundaries. Protobuf encodes a
message but does not delimit consecutive top-level messages. The proposed simple framing is:

```text
[4-byte unsigned payload length, big-endian][that many bytes of Protobuf payload]
```

The receiver buffers partial headers/payloads, validates the announced size against a cap,
and decodes only complete payloads. It must also handle multiple frames arriving together.
A serialized writer handles partial writes without interleaving different frames. The service
envelope carries message kind, request ID, and operation data; edit operations additionally
carry document ID, transaction ID, expected revision, and canonical source ranges.

This supplies framing and serialization. We still implement correlation, subscriptions,
errors, flow control, bounded queues, cancellation policy, reconnect, authentication/TLS,
and duplicate-edit handling. gRPC provides more of the RPC machinery, using its own framing
over HTTP/2. Custom framing is not inherently faster; benchmark it.

Large frames on one TCP connection can delay urgent messages. Chunk/schedule bulk transfers
and test acknowledgements under load. Multiple logical streams do not eliminate TCP's
connection-level head-of-line effects. See [TCP](https://www.rfc-editor.org/rfc/rfc9293.html),
[Protobuf message delimiting](https://protobuf.dev/programming-guides/techniques/), and the
[gRPC HTTP/2 protocol](https://github.com/grpc/grpc/blob/master/doc/PROTOCOL-HTTP2.md).

### Shared memory and TCP

Ordinary TCP, including loopback, does not become a shared-memory payload transport merely
because both endpoints are local. A messaging layer can negotiate shared memory on the same
host and serialize equivalent content for remote peers. Portable messages must never require
process pointers or host-local shared-memory handles.

Zenoh was the closest discussed match to that requirement. Its published design describes
local shared-memory payloads with ordinary network delivery when required; the reviewed
1.10 material still identified the shared-memory API as unstable. Treat support claims as
items to validate, including Windows/macOS/Linux bindings and cleanup after crashes.
See [shared-memory design](https://github.com/eclipse-zenoh/roadmap/blob/main/rfcs/ALL/SHM.md)
and [Zenoh 1.10](https://zenoh.io/blog/2026-08-17-zenoh-1.10/).

IBM SMC was also discussed as specialized socket-compatible infrastructure, not a general
portable transport choice for desktop editors. No shared-memory mechanism has been adopted.

## Emacs comparison

Emacs uses a custom text protocol over a local Unix-domain socket where available, or TCP.
Requests are newline-terminated command sequences with escaped arguments, covering file
visits, Lisp evaluation, frame creation, and terminal coordination. TCP uses an authentication
secret from a server information file; the protocol itself is unencrypted, and the manual
describes SSH forwarding for remote use.

The architectural distinction matters: the Emacs process owns buffers, editing, Lisp, and
rendering. `emacsclient` asks it to create a GUI frame or attach a terminal; on Unix, Emacs
accesses the terminal supplied by the client directly. It is not an independently rendering
frontend exchanging every edit and screen update through the control socket.

Emacs demonstrates a persistent editor serving multiple views. Our proposed independent
frontends need a richer revision/update service. TCP access alone also does not provide a
remote graphical display channel. Sources: [Emacs server](https://www.gnu.org/software/emacs/manual/html_node/emacs/Emacs-Server.html),
[client options](https://www.gnu.org/software/emacs/manual/html_node/emacs/emacsclient-Options.html),
[TCP server](https://www.gnu.org/software/emacs/manual/html_node/emacs/TCP-Emacs-server.html),
[protocol implementation](https://github.com/emacs-mirror/emacs/blob/master/lisp/server.el), and
[multiple terminals](https://www.gnu.org/software/emacs/manual/html_node/elisp/Multiple-Terminals.html).

## Concrete continuation steps

As of 2026-12-03, steps 1, 2, 4, and 5 are postponed with Linux, Windows, and the transport
evaluation. Step 3 (a serializable contract) still guides the in-process session API. The engine
track (style resolution, index and links, fragments and transclusion) goes first. The
editing vertical slice from step 6 follows on macOS, without its transport choice, and
then step 7.

1. Read this hand-off, `AGENTS.md`, and the design's shared implementation plan. Consolidate
   native Windows validation/host/terminal work into that plan; retain the distinction
   between intended targets and platforms actually tested.
2. Establish native macOS/Linux/Windows build and runtime evidence using pinned toolchains.
   Adapt coverage tooling and isolate demonstrated platform differences. Do not infer Swift
   engine portability from networking-library support or vice versa.
3. Define a small serializable service contract: negotiate, open/read snapshot, apply edit,
   acknowledge, subscribe to deltas, and resynchronize. Specify revision conflicts and
   transaction deduplication/recovery semantics before selecting a transport.
4. Build equivalent transport prototypes around a minimal authoritative document state.
   Compare gRPC/Protobuf, framed TCP/Protobuf, and Zenoh. If Swift integrations fail a platform
   requirement, evaluate an adapter or different-language transport implementation explicitly.
5. Measure persistent sessions on all three operating systems, both locally and across two
   machines or controlled RTTs. Use small edit bursts, 1 MiB/10 MiB snapshots, bulk analysis,
   slow readers, abrupt close, missing acknowledgements, reconnect, and backend restart.
   Record p50/p95/p99 acknowledgement latency, frontend feedback separately, CPU, allocations,
   copies, retained memory, and idle behavior. Publish exact runtime/toolchain/hardware details.
6. Choose transport and language boundaries from that evidence, then implement the shared
   editing vertical slice: source storage, transactions/history, snapshots, source-mode
   presentation, terminal proof, and graphical proof. Rerun transport tests with the real engine.
7. Add mapped rendered editing, optional LSP, and reference/index services in the staged order.
   Maintain matching test targets, meaningful property/replay tests, and coverage gates.

The existing eight milestones are: portability, storage/maps, transactions/views,
synchronization/presentation, frontend proofs, optional LSP, references/host services, and
performance/delivery. The transport prototype is an early decision experiment; it should not
require completion of the full engine first.

Open decisions: production transport/runtime, final Windows delivery scope and GUI toolkit,
Linux GUI toolkit, dependency deployment minima, durable recovery storage, analysis invalidation
strategy, and any language migration. No comparative benchmark or production readiness claim
has been established. Commit pending documentation only when explicitly requested.
