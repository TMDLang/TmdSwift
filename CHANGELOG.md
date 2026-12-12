# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2026-12-12

### Added
- Added the notation-only `{v}` breath mark to the parser, validator, formatter, LSP, VS Code grammar, and MusicXML, LilyPond, and ABC exporters. Playback timing and MIDI output are unchanged.
- Added repeat, volta, barline, and lyric stanza engraving, with options to flatten repeats.
- Added Swift MCP integration and an engraving regression score.

### Fixed
- Preserved explicit lyric stanzas when flattening, including pickup and repeat boundaries.
- Aligned lyric grids and formatter behavior, including underscore rests and selection of lyric-bearing vocal tracks.

## [0.2.6] - 2026-10-27

### Added
- Expanded the AI TMD skill with simultaneous multi-note syntax, prototype and macro rules, checker workflows, and CLI/MCP guidance.

### Changed
- Clarified the distinction between `?=` sounding movable-do context and `key=` printed key-signature metadata.
- Documented the supported fixed-pitch entry attribute `[pitchMode=fixed]` and current refactoring／inspection workflows.

## [0.2.5] - 2026-10-11

### Added
- **Music Braille Exporter (`TmdBraille`)**:
  - Added `TmdBrailleGenerator` supporting 6-dot Unicode Braille (`.brl`) and North American Braille ASCII (`.brf`) in both `part-by-part` and `bar-over-bar` layouts, along with CLI flags (`-b`, `--braille-output`, `--brl-output`, `--brf-output`, `--braille-layout`) and VS Code export integration.
- **Unified Score Validator (`TmdScoreValidator`) & Batch Check (`tmd check`)**:
  - Added semantic validation rules (`E-SYNTAX`, `E-EMPTY-SCORE`, `E-MEASURE-MISMATCH`, `W-NO-PLAYBACK`, `W-ORPHAN-SECTION`, `W-MISSING-SECTION`, `W-EMPTY-TRACK`, `W-INSTRUMENT-INCONSISTENT`, `W-TRAILING-TIE`, `W-CHORD-QUALITY-UNKNOWN`), batch directory checking, and `--json` / `--markdown` output formats.

### Changed
- **Single Source of Truth (SSOT) & Cross-Platform Parity**:
  - Consolidated exporter preparation (`Sheet.preparedForExport()`), timeline tempo integration (`TmdPlaybackRenderer.durationInSeconds`), monophonic vocal note extraction (`VocaloidNoteItem`), extended chord quality tables, MIDI channel/pan assignment, and CLI refactor OptionGroups.
  - Aligned LSP completion (15-key major/minor diatonic chords, prefix filtering, auto-closed `}` handling), JSON-RPC string/integer IDs, Inspector cached locale re-rendering, and CLI flags (`--play` pre-validation, `--instrument` for vocal exports) with `tmd-ts`.

### Fixed
- **Core, Playback & Exporter Correctness**:
  - Preserved `Sheet.declaredKey` across `TmdMacroEvaluator.expandMacros` and supported `[pitchMode=fixed]` across `TmdRefactor`, `TmdMeasureLexerFallback`, and `TmdSongTonalityAnalyzer`.
  - Fixed `TmdMeasureRenderer` state retention across sections and per-instrument trailing empty measure trimming.
  - Fixed VSQ Shift-JIS/UTF-8 double-encoding, non-4/4 `preMeasure` calculation, simultaneous chord/note duration advancing in LilyPond/ABC, `min` key suffixes, Reaper program change clamping, and `PercussiveOrgan` percussion classification.

## [0.2.3] - 2026-10-05

### Added
- Added humming-to-TMD recording in the VS Code extension, including Windows and Linux microphone capture.
- Added chord autocomplete and expanded score inspection and refactoring workflows.

### Changed
- Reorganized parser, lexer, diagnostics, inspection, refactoring, playback, and LSP responsibilities around explicit architecture boundaries.
- Unified Swift public type naming under the `Tmd` prefix and made AST-based validation and shared lexing canonical.
- Improved Windows VS Code CLI discovery and process invocation.

### Fixed
- Corrected playback timeline handling and aligned parsing, macro expansion, and export behavior with the language specification.

## [0.2.1] - 2026-09-28

### Changed
- Aligned macro parsing and playback semantics with the current TMD specification.
- Explicit `key=` directives now remain notation metadata and do not transpose sounding pitches.
- Prototype-only macro sources, strict macro arguments, canon duration bounds, and canonical entry-offset syntax are enforced.
- Legacy inline fixed-pitch directives are rejected in favor of `[pitchMode=fixed]`.

## [0.1.6] - 2026-09-19

### Added
- **Song Profile & Inspector (`tmd inspect`)**:
  - Added `TMDSongInspector` providing song timeline analysis, section durations in seconds and measures, peak track arrangement density, chord vocabulary, and vocal/instrument pitch ranges with exact highest/lowest notes, semitones, and octave spans.
  - Added `tmd inspect <file> [--json]` command for terminal output and automated JSON pipelines.
  - Added VS Code extension integration with `tmd.inspectSong`, LM Tool `tmd_inspect`, and `@tmd /inspect` Copilot prompt.
- **Score Refactoring & Arranging Operations (`tmd refactor`)**:
  - Added commands for `double-grid`, `halve-grid`, `rename-instrument`, `rename-section`, `duplicate-track`, `generate-harmony`, `extract-instrument`, and `inline-orders`.
  - Added VS Code refactoring commands with input prompts.
- **Documentation & Architecture**:
  - Added `docs/FAQ.md` addressing architectural design choices, comparison with DAW / LilyPond / ABC, and background on creator Chen, Chih-Han (阿怪).
  - Documented "Divide and Conquer: Composable Music Architecture" and human-AI feedback loops in `README.md`.
  - Added Hero Image with VS Code extension preview in `README.md`.

## [0.1.5] - 2026-09-11

### Added
- **REAPER Project (.rpp) Exporter (`TmdReaper`)**:
  - Export multi-track TMD scores to Cockos REAPER project files with tempo envelopes, section markers, and inline MIDI data.
- **ChordPro Notation Exporter (`TmdChordPro`)**:
  - Export lead sheets and harmonic charts directly to ChordPro format (`.cho`).
- **VOCALOID Exporters (`TmdVocaloid`)**:
  - Export vocal tracks to VOCALOID2 (`.vsq`) and VOCALOID3/4 (`.vsqx`) formats with phoneme resolution (kana/romaji to X-SAMPA).
- **Full 128 General MIDI Instrument Mapping**:
  - Added complete coverage of all 128 GM instruments and numeric program changes.
- **Improved Syntax Error Reporting**:
  - The parser now reports expected tokens upon encountering syntax errors to aid debugging.
- **Sample Scores & Demos**:
  - Added *The ZONBLE Fugue* (Baroque chamber orchestra), *RSA Asymmetric Cryptography Symphony*, and diverse band arrangements.
  - Linked official vocal and instrumental demos for the project theme song *Legacy*.

## [0.1.4] - 2026-09-07

### Added
- **Windows / Linux CI & Release Automation**:
  - Added comprehensive multi-platform CI pipeline (`.github/workflows/ci.yml`) covering macOS, Ubuntu Linux, and Windows x64.
  - Added automated GitHub Release deployment workflow (`.github/workflows/release.yml`) producing Linux static binaries (`x86_64`, `aarch64`), macOS Universal Binaries (`arm64` + `x86_64`), and Windows x64 zip bundles packaged with required Swift runtime DLLs.
- **VS Code Extension TMD Export Integration**:
  - Added export commands to VS Code extension (`editor/vscode/extension.js` and `package.json`):
    - Export to MIDI (`.mid`), MusicXML (`.musicxml`), ABC Notation (`.abc`), LilyPond (`.ly`), PDF via LilyPond (`.pdf`), and offline WAV audio (`.wav`).
    - Audio preview playback directly in terminal from editor title bar and context menu.
    - Added one-click command to install AI agent skills (`tmd.installSkills`).


## [0.1.3] - 2026-09-06

### Added
- **AI Agent Skill Target (`TmdSkill`)**:
  - Added `TmdSkill` framework target and `tmd --install-skills` CLI command to automatically deploy TMD skill documentation (`SKILL.md`) to Codex, Claude Code, Antigravity, and Gemini agent directories.
  - Added comprehensive AI composition methodology covering Modular Section-Based Chunking, motif-driven architecture, human composition principles, and counterpoint techniques (Strict Canon with measure offsets `@|+N|` and Fugue structures).
- **AI Co-Composing Documentation**:
  - Added `docs/AI-Co-Composing-With-TMD.md` detailing collaborative patterns: melody arranging, motif continuation, re-harmonization, song structuring, and audio validation loops.
- **AI Collaboration Section in README**:
  - Highlighted AI co-composition capabilities and one-click skill installation instructions.

### Fixed
- **WAV Audio Offline Rendering Truncation**:
  - Fixed rendered WAV files clipping before final notes decayed. Durations are now computed precisely via CoreAudio's `MusicSequenceGetSecondsForBeats` with dynamic tempo mapping plus a 2.5-second release reverb tail.
- **CI Test Graph Stability**:
  - Configured `swift test --no-parallel` to prevent macOS system-level CoreAudio AUGraph concurrency collisions during test execution.

## [0.1.2] - 2026-09-05

### Added
- **Sample Scores & Syntax Enhancements**:
  - Added comprehensive sample scores including `sample/zk3.tmd` and `sample/zk3_symphony.tmd`.
  - Added chord octave shifting support (`[6_m]`, `[1^]`).
  - Added support for tie extensions and negative measure offsets.

### Fixed
- Fixed section divider parsing issues and legacy section marker compatibility.

## [0.1.1] - 2026-09-04

### Fixed
- Fixed integer arithmetic overflow handling during fast tempo tick calculations.

## [0.1.0] - 2026-09-04

### Added
- Initial public release of `TmdSwift`.
- Modern Swift parser, tokenizer, AST, and formatter for TMD (Timebase Mark Down).
- Multi-track Standard MIDI (SMF Type 1) exporter (`TmdMIDI`).
- MusicXML 4.0 Partwise exporter (`TmdMusicXML`).
- LilyPond source and PDF rendering exporter (`TmdLilyPond`).
- ABC Notation v2.1+ exporter (`TmdABC`).
- CoreAudio offline WAV synthesizer (`TmdAudio`).
- Command-line tool `tmd` (`TmdCLI`).
- Initial VS Code syntax highlighting extension (`editor/vscode`).
