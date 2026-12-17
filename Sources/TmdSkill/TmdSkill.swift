import Foundation

/// Provides skill definition content and installation utilities for AI agents (Codex, Antigravity, Claude, etc.).
public enum TmdSkill {
    /// Unique identifier for the skill.
    public static let skillName = "tmd"

    /// The complete SKILL.md markdown text containing YAML frontmatter and comprehensive instructions for writing TMD music scores.
    public static let skillMarkdown: String = """
        ---
        name: tmd
        description: >-
          Comprehensive guide and reference for writing, parsing, checking, and exporting music scores using TMD (Timebase Mark Down).
          Use this skill whenever you need to create, edit, debug, verify measure consistency, or generate .tmd music scores, lead sheets, chord progressions,
          numbered musical notation (jianpu), multi-track arrangements, or compile and validate them with the tmd CLI tool and MCP servers.
        ---

        # TMD (Timebase Mark Down) Music Score Specification & Guide

        TMD is a plain-text musical notation DSL designed by Taiwanese composer and music producer Chen, Chih-Han / aguai (阿怪, 1974–2019, composer of A-Mei's "Three Days and Three Nights").
        It allows musicians and arrangers to describe multi-track songs, numbered musical notation (jianpu / movable-do solfege), chord progressions, tuplets, and playback arrangements in a concise, human-readable text format.

        The `tmd` CLI tool compiles `.tmd` files, verifies measure consistency (`tmd check`), and can export them to MIDI, MusicXML, LilyPond (.ly / PDF), ABC notation (.abc), REAPER (.rpp), ChordPro (.cho), or render offline audio to WAV.
        When running under Model Context Protocol (MCP) or Web Studio, AI agents have access to `check_tmd` / `checkTmd` tools to automatically inspect and diagnose measure beat mismatches and execution order issues.
        Before choosing a command, run `tmd --help`; use `tmd <subcommand> --help` for complete subcommand options. Use `tmd --mcp` when an MCP client needs the TMD tools, or `tmd --install-mcp` to install client configuration. Start writing from the user's current score and requirements instead of scanning unrelated `.tmd` files in the directory; read other scores only when explicitly requested or needed for comparison/debugging.

        ---

        ## 1. Minimal File Structure

        Every TMD score MUST start with `::SCORE::`.
        A minimal valid TMD file consists of:

        ```tmd
        ::SCORE::
        ** Song Title **
        != 120
        ?= C
        <4/4>

        intro:Piano@|0|{
            <4*>
            1 2 3 4
        }

        -> intro ->#
        ```

        ### Essential Components:
        1. **Header**: `::SCORE::` (must be at the beginning of the score).
        2. **Title**: `** Title **` (enclosed in double asterisks).
        3. **Tempo**: `!= 120` (in BPM, supports integer or decimals like `!= 120.5`).
        4. **Pitch Center / Key Signature**: `?= C` (movable-do base tonic letter `C`..`B`, optional sharp `'` or flat `,`, e.g., `?= A'`, `?= E,`).
        5. **Printed key signature (Optional)**: `key= Bm` or `Key= Bm` is notation metadata for engraved/printed output. Use it only when a printed score or notation export needs an explicit key signature; it does not change sounding pitches. `?=` controls the movable-do pitch center and playback pitch context.
        6. **Time Signature**: `<4/4>` (numerator/denominator, e.g. `<3/4>`, `<6/8>`).
        7. **Entries / Assignment Tracks**: `name:assignment@|offset|{ ... }`.
        8. **Playback Flow**: `-> section1 -> section2 ->#` (must start with `->` and terminate with `->#`).

        ---

        ## 2. Metadata and Comments

        ### Comments
        Block comments use `/* ... */` and can span multiple lines:
        ```tmd
        /* This is a comment. It will be ignored by the parser. */
        ```

        ### Song Metadata Credits
        TMD supports credit shorthand using `~ "..."` and named metadata using `=~:__KEY__= "..."`:
        ```tmd
        ~ "lyrics: aguai"
        ~ "composer: aguai"
        ~ "arranger: Martin Tang"
        =~:__ALBUM__= "May 1998"
        ```
        Recognized credit prefix mappings for `~` include:
        - Chinese prefixes `詞：`, `曲：`, `編：` or direct keys.

        ---

        ## 3. Paragraphs and Instrument Tracks

        Syntax:
        ```tmd
        section_name:instrument_name@|start_measure|{
            <note_length*>
            music_units...
        }
        ```

        - **`section_name`**: Logical section name (e.g. `intro`, `verse`, `chorus`, `A`, `B`, `bridge`, `ending`).
        - **`instrument_name`**: Track/instrument label (e.g. `Piano`, `Guitar`, `Bass`, `Drums`, `Vocal`, `CHORD`, `Strings`).
          Common names are mapped to General MIDI instruments automatically (e.g., `Piano` -> Grand Piano, `Guitar` -> Steel String Guitar, `Drums` / `Groove` -> Channel 10 Drum kit).
        - **`start_measure`**: Entry measure offset inside `|...|` (e.g. `@|0|`, `@|+4|`, `@|-1|`).
          - `@|0|` or `@|+0|`: Enters at the beginning of the section.
          - `@|+4|`: Enters 4 measures after the section begins.
          - `@|-1|`: Enters 1 measure before the section begins (pick-up / anticipation measure).
          - Can also omit pipes: `@0` or `@|0|`.

        Multiple tracks can share the same section name:
        ```tmd
        intro:CHORD@|0|{
            <2*>
            [1] - [4] -
        }

        intro:Piano@|0|{
            <4*>
            1 2 3 4
        }
        ```

        An entry without an instrument assignment is a **prototype**, not a standalone track:

        ```tmd
        Theme{
            <4*>
            1 2 3 4
        }
        ```

        Prototypes are instantiated only by playback macros such as `play`, `loop`, or `canon`. They must not contain tempo, key, meter, dynamics, or fixed-pitch modifiers, and they are not exported as an implicit Piano track.

        ---

        ## 4. Sections and Rhythm Grid

        Inside a paragraph, music is organized into sections defined by a base subdivision:
        ```tmd
        <note_length*>
        ```
        Where `note_length` defines how many notes of this unit equal a whole note (semibreve):
        - `<1*>`: Whole notes
        - `<2*>`: Half notes
        - `<4*>`: Quarter notes
        - `<8*>`: Eighth notes
        - `<16*>`: Sixteenth notes

        Bar line dividers `|` are optional visual separators for readability and are ignored by the parser:
        ```tmd
        <4*>
        | 1 2 3 4 | 5 - 5 - |
        ```

        ---

        ## 5. Musical Units

        ### 5.1 Numbered Musical Notation (Jianpu / Movable-Do Solfege)
        Numbered scale degrees:
        - `1`: Do
        - `2`: Re
        - `3`: Mi
        - `4`: Fa
        - `5`: Sol
        - `6`: La
        - `7`: Ti

        ### 5.2 Accidentals
        - `'` (single quote): Sharp (♯)
        - `,` (comma): Flat (♭)

        Examples: `1'` (C# / Sharp Do), `7,` (B♭ / Flat Ti).

        ### 5.3 Octave Displacements
        - `^`: Higher octave. Multiple `^` raise by multiple octaves (e.g., `1^^`).
        - `_`: Lower octave. Multiple `_` lower by multiple octaves (e.g., `1__`).

        > **CRITICAL RULE**: Always write the accidental FIRST, then the octave displacement:
        > - Correct: `1'^` (Sharp Do, one octave up), `7,_` (Flat Ti, one octave down).
        > - Incorrect: `1^'` or `7_,` (syntax error).

        ### 5.4 Rests
        - `0`: Rest of 1 base note length.
        - `0 - - -`: Whole-measure rest in `<4*>` (or `0---`).

        ### 5.5 Ties and Duration Extensions
        - `-`: Extends the previous note, chord, or rest by 1 base unit length.
        Example in `<4*>` (quarter-note grid):
        ```tmd
        1 -        /* Half note (2 beats) */
        1 - - -    /* Whole note (4 beats) */
        ```

        ### 5.6 Simultaneous Multi-Notes
        TMD supports both named chord symbols and explicit simultaneous multi-notes. Use `+` between numbered notes when the notes must sound simultaneously on the same beat; use square brackets for a harmonic chord symbol or chord label. These are complementary syntaxes and may both be used in the same score:

        ```tmd
        <4*>
        1+3+5 - - -    /* Do, Mi, and Sol together for one whole note */
        1+3 4+6         /* Two simultaneous dyads; each group uses one base unit */
        ```

        `1+3+5` is one rhythmic unit for measure counting, not three sequential beats. Accidentals and octave marks belong to each note (`1'+3^+5_`). A chord symbol such as `[Cmaj7]` expresses harmonic identity, while `1+3+5` expresses the actual simultaneous numbered pitches/voicing; do not treat one as a replacement for the other.

        ### 5.7 Chords
        Chords are wrapped in square brackets `[...]`.
        Can be written as:
        - Letter roots: `[C]`, `[Cmaj7]`, `[Am]`, `[Am7]`, `[F]`, `[G7]`, `[Bb]`, `[D7#9]`, `[Dm7-5]`, `[Csus4]`
        - Movable-do numbered chord degrees: `[1]` (I), `[6m]` (vi), `[4]` (IV), `[5]` (V), `[2m7]` (ii7)
        - Chords can also take octaves: `[6_m]` (lower octave minor sixth), `[1^]`
        - Chords can be sustained with ties: `[Cmaj7] - - -`

        ### 5.8 Percussion & Drums (Channel 10)
        Percussion tracks (`Drums`, `Percussion`, `Groove`) send MIDI events to standard General MIDI Channel 10:
        - Standard Drum Hits:
          - `B` / `D`: Bass Drum (Kick Drum 1, MIDI pitch 36).
          - `S`: Snare Drum (Acoustic Snare, MIDI pitch 38).
          - `X`: Closed Hi-Hat (MIDI pitch 42).
          - `O`: Open Hi-Hat (MIDI pitch 46).
          - `T`: Low-Mid Tom (MIDI pitch 45).
          - `C`: Crash Cymbal 1 (MIDI pitch 49).
        - Lowercase letters (`b`, `d`, `s`, `x`, `o`, `t`, `c`) represent lighter velocity / ghost hits.
        Example:
        ```tmd
        intro:Drums@|0|{
            <16*>
            X-X- S-X- X-X- S-X-
            B-0- 0-0- B-B- 0-0-
        }
        ```

        > **Note on Timpani vs. Drum Kit**:
        > Timpani (Program 47) is a **pitched melodic instrument**, NOT General MIDI Channel 10 percussion.
        > - Acoustic Timpani kettle drums operate in the pitch range `D2` to `A3` (MIDI 38–57).
        > - In standard TMD soundfonts (e.g., Apple DLS `gs_instruments.dls`), Timpani produces its deepest, resonant orchestral thunder ("咚！咚！咚！") when written in the lower octave: `2__` (D2, MIDI 38) to `1_` (C3, MIDI 48).
        > - Since Timpani is tuned to specific harmonic fundamental pitches, use the entry attribute `[pitchMode=fixed]` (e.g. `intro:Timpani[pitchMode=fixed]@|0|{ ... }`) so global order transpositions (e.g. `-> {?+3} -> C`) do not shift kettle pitches unexpectedly.

        ### 5.9 Tuplets and Rhythmic Groupings
        Syntax:
        ```tmd
        (units...)%(dashes)
        ```
        The number of dashes in `%(...)` defines how many base beats the group occupies:
        - `(1 2 3)%(--)`: Triplet fitting 3 notes into the time of 2 base beats.
        - `(7, 1)%(--)`: 2 notes fitting into 2 base beats.
        - `(1 2 3 4 5)%(--)`: 5-tuplet over 2 base beats.

        ### 5.10 Vocal Lyrics & Grid-Counting Alignment (`L|`, `L1|`..`L64|`)
        Vocal lyrics are placed directly beneath their corresponding melodic measure line using `L|` (single stanza) or `L1|`..`L64|` (multi-stanza verses):
        ```tmd
        verse:Vocal@|0|{
            <4*>
            | [C] 1 2 3 5 | [G] (6 5)%(--) 3 0 |
            L1| 春 風 吹 過 | (山 崗) - 0 |
            L2| 秋 雨 落 在 | (池 塘) - 0 |
        }
        ```
        - **The Grid-Counting Principle ("算格子精神")**:
          - Every sounding melodic note slot in a measure must correspond **1:1** to a sounding lyric token.
          - **Sounding Tokens (1 slot each)**:
            - A sung syllable or word (e.g., `春`, `風`, `twinkle`, or hyphenated Western syllables `to-` `day`).
            - `-` (Melisma tie): Sustains the previous syllable across another note or across a barline (`| 5 - | - 0 |` paired with `L| 歌 - | - 0 |`).
            - `0` or `_` (Rest placeholder): Matches a melodic rest `0` (trailing rests at the end of a measure may also be omitted in the lyric line).
          - **Transparent Tokens (0 slots)**:
            - Standalone quotation marks and brackets (`「`, `」`, `『`, `』`, `“`, `”`, `（`, `）`) consume **zero** slots. They are attached to adjacent syllables in engraved sheet music (`rawText`) and stripped (`cleanWord`) when exporting to voice synthesizers (MIDI `0xFF 0x05`, VOCALOID `.vsqx`, UTAU `.ust`).
          - **One Note = One Syllable Invariance (Tuplets)**:
            - Never cram multiple space-separated syllables onto a single note. When singing multiple syllables inside one beat, subdivide the melody into a tuplet `(1 1)%(--)` and group the lyrics in matching parentheses `(你 好)`.
          - **Simultaneous Multi-Notes (`1+3`)**:
            - A simultaneous dyad/chord (`1+3` or `1+3+5`) is 1 rhythmic slot and takes 1 lyric token.
          - **Stanza Numbering**:
            - Stanzas are indexed `L1|` through `L64|` (`L0|` is invalid). When a measure has multiple stanzas, `tmd format` sorts them numerically (`L1|` before `L2|`).

        ---

        ## 6. Section Directives (Mid-Score & Local Track Changes)

        You can place inline directives anywhere inside a section between notes:
        - `{!= 140}`: Absolute tempo change (BPM).
        - `{!+ 10}`: Relative tempo change (+10 BPM).
        - `{?= D}`: Absolute pitch center / movable-do base change to D.
        - `{?+ 2}`: Relative key transposition up 2 semitones.
        - `{?- 2}`: Relative key transposition down 2 semitones.
        - `{key= F#m}`: Mid-score notation key-signature marker for sheet engraving (e.g. F# minor); it does not change sounding pitches.
        - `{p}`, `{f}`, `{pp}`, `{mp}`, `{mf}`, `{ff}`: Dynamics markings (controls MIDI playback velocity and renders dynamic hairpins/symbols in MusicXML, LilyPond, ABC).
        - `[pitchMode=fixed]` on the entry header (e.g. `section:Timpani[pitchMode=fixed]@|0|{ ... }`) forces **Fixed Pitch** (locks `keyOffset = 0`, immune to song-level playback transpositions like `-> {?+3} -> ...`). The inline forms `{?=fixed}` and `{? fixed}` are unsupported. Ideal for Timpani, Sound FX, or non-transposing tracks.
        - `{<3/4>}`: Time signature change to 3/4.

        Directives at the same position are applied in source order before note events. A time-signature change in the middle of a measure is invalid.

        Example:
        ```tmd
        <4*>
        | {p} 1 2 {f} 3 4 |
        ```

        ### 6.1 Breath marks

        Use `{v}` (lowercase, with no spaces inside the braces) after a melodic note or multi-note to mark where to breathe. For a sustained note, place it after the last tie extension, as in `1 - {v}`. A breath mark uses no beats or lyric slots and leaves MIDI and audio playback timing unchanged.

        In 4/4, this measure still has four beats:

        ```tmd
        <4*>
        | 1 - {v} 2 3 |
        ```

        Place `{v}` only in musical measures, including inside tuplets. Keep it out of score headers, playback orders, and lyric lines. It can attach across a barline to the immediately preceding note. Placing it at track start, after a rest, on a chord or percussion track, or before a tie continuation triggers a checker warning. Repeated marks at the same rhythmic position collapse into one.

        MusicXML renders `<breath-mark/>`, LilyPond renders `\\breathe`, and ABC renders `!breath!`.

        ---

        ## 7. Arrangement and Playback Orders

        The playback arrangement directs the performance flow and modulations from beginning to end:
        ```tmd
        -> intro -> A -> B -> {?+3} -> C -> ending ->#
        ```

        Rules:
        - Starts with `->`.
        - References section names defined in paragraphs: `-> intro -> verse -> chorus`.
        - Supports multi-stanza lyric selectors (`section[Lk]`):
          - `-> verse[L1] -> chorus -> verse[L2] -> chorus ->#` selects stanza `L1` on the first pass of `verse` and `L2` on the second pass.
          - Broadcasts globally across all tracks in that section defining `Lk`; auxiliary tracks (e.g. `BackingVocal`) with only default `L|` automatically fall back to `L|`.
        - Supports key modulations during playback:
          - `{?+3}`: Modulate up 3 semitones.
          - `{?-2}`: Modulate down 2 semitones.
          - `{?=G}`: Modulate to absolute key G.
        - Supports S-Expression macro combinators:
          - `(play <Theme> <Instrument>)`: Bind abstract theme to an instrument track.
          - `(loop <Theme> <Instrument> <times>)`: Repeat theme sequentially.
          - `(canon <Theme> (<Inst1> <Inst2> ...) <bar_offset>)`: Auto-stagger voices in strict canon.
          - `(layer <expr1> <expr2> ...)`: Concurrently play multiple voices/sections.
          - `(seq <expr1> <expr2> ...)`: Sequentially chain multiple expressions.
          - `(transpose <Theme> <semitones>)`: Transpose a prototype or nested expression.
          - `(reverse <Theme>)`, `(flip <Theme>)`: Apply retrograde or inversion transformations.
          - `(major <Theme>)`, `(minor <Theme>)`: Apply modal transformations.
          - `(vary <Theme> <modifiers...>)`: Combine transformations such as pitch transposition (`+7`), inversion (`flip`), retrograde (`reverse`), or modal shift (`minor`/`major`).
        - Macro arguments refer to prototypes, not concrete assigned sections; run `tmd check` to catch unknown prototypes, invalid arguments, and macro expansion failures.
        - Ends with `->#` (terminator).

        ---

        ## 8. Complete Working Example

        ```tmd
        ::SCORE::
        ** Sample Track **
        != 133
        ?= A'
        <4/4>

        intro:CHORD@|0|{
            <2*>
            |[1] - | - [7,] |
            |[1] - | - [7,] |
            <4*>
            [1] - - - [7,] - - -
        }

        intro:Chorus-1@|+4|{
            <16*>
            1_- 1_ - 1_ - - 1_ - 1_ - 1_ 1_ - - -
            1_- 1_ - 1_ - - 1_ - 1_ - 1_ 1_ - - -
        }

        intro:Guitar@|0|{
            <16*>
            (7,1)%(--) 1 (7,1)%(--) 1 (7,1)%(--) 1 (7,1)%(--) 6 7, 6 7, 6
            (7,1)%(--) 1 (7,1)%(--) 1 (7,1)%(--) 1 (7,1)%(--) 6 7, 6 7, 6
        }

        A:CHORD@|0|{
            <2*>
            |[1] - | - - |
            |[5] - | - - |
            |[6m] -| [5] -|
            |[4] - | [5] - |
        }

        -> intro -> A -> {?-3} -> A -> {?+3} -> ending ->#
        ```

        ---

        ## 9. Using the `tmd` CLI Tool

        Compile and verify TMD files:
        ```bash
        # 1. Parse and print score summary
        tmd score.tmd -p

        # 2. Export to Standard MIDI file (.mid)
        tmd score.tmd -m score.mid

        # 3. Export to MusicXML (.musicxml) for MuseScore/Sibelius
        tmd score.tmd -x score.musicxml

        # 4. Export to LilyPond (.ly) or render PDF
        tmd score.tmd -l score.ly
        tmd score.tmd --pdf-output score.pdf

        # 5. Export to ABC notation (.abc) for web sheets (abcjs)
        tmd score.tmd -a score.abc
        tmd score.tmd --flatten-repeats -a score.abc
        tmd score.tmd --flatten-repeats -x score.musicxml
        tmd score.tmd --flatten-repeats -l score.ly

        # 6. Export to ChordPro (.cho) lead sheet
        tmd score.tmd -c score.cho

        # 7. Render offline WAV audio (macOS DLS / SoundFont)
        tmd score.tmd -w output.wav

        # 8. Export vocal track to VOCALOID (.vsq, .vsqx)
        tmd score.tmd --vsq-output vocal.vsq --singer Miku
        tmd score.tmd --vsqx-output vocal.vsqx --singer Miku

        # 9. Export vocal track to UTAU / OpenUtau (.ust)
        tmd score.tmd -u vocal.ust

        # 10. Check measure consistency and beat accuracy (Essential for AI self-verification)
        tmd check score.tmd

        # 11. Check strictly, emit JSON diagnostics, or scan Markdown TMD blocks
        tmd check --strict --json score.tmd
        tmd check --markdown docs/

        # 12. Inspect musical profile (tessitura, duration, chords, density)
        tmd inspect score.tmd
        tmd inspect score.tmd --json

        # 13. Generate section/track outline with source locations
        tmd outline score.tmd --json

        # 14. Format document layout and indentation
        tmd format score.tmd -i

        # 15. Refactor safely (also supports rename-section, rename-instrument, extract-instrument)
        tmd refactor double-grid score.tmd -i
        # Other refactors: halve-grid, optimize-grid, duplicate-track, generate-harmony,
        # inline-orders, and transpose (use `tmd refactor --help` for options).

        # 16. Install this skill into AI agent directories
        tmd --install-skills

        # 17. Export Music Braille, optionally filtering section/instrument
        tmd score.tmd -b score.brl --braille-layout bar-over-bar

        # 18. Inspect as SVG/HTML or generate a shareable Studio URL
        tmd inspect score.tmd --svg
        tmd inspect score.tmd --html
        tmd studio-url score.tmd

        # 19. Register the MCP server for supported AI clients
        tmd --install-mcp

        # 20. Force an export only after reviewing validation errors
        tmd score.tmd --force -m score.mid
        ```

        For AI self-verification, write a small section first—even if its final note count is not yet calculated—then run `tmd check <file.tmd>`. The checker reports syntax, S-expression/macro expansion, timeline overlap, conflicting tempo directives, measure-beat, vocal lyric 1:1 grid slot alignment (`E-LYRIC-COUNT`, `E-LYRIC-GROUP`, `E-STANZA-ZERO`, `E-STANZA-RANGE`, `E-STANZA-DUPLICATE`, `W-STANZA-GAP`), chord, unused-entry, instrument, section-length, and tempo-range diagnostics; it reports expected/found beat counts and lyric slot counts but does not invent missing notes. Use its suggestions to add ties (`-`) or rests (`0`) and iterate. In particular, write `1+3+5`, not `[1 3 5]`, for simultaneous numbered notes. Follow with `tmd format` (which normalizes compact note sequences like `1 234` ➔ `1 2 3 4`, completes outer barlines `| ... |`, strips inner tuplet/chord padding `(1 2)%(-)` / `[C]`, orders note modifiers `1'^`, and sorts `L1|`..`L64|` stanzas), `tmd outline`, and `tmd inspect --json` when structural or musical-profile feedback is useful. Use `tmd -p` to inspect the parsed summary, and `tmd --play` or `tmd -w preview.wav` for an ear check. MCP exposes `get_tmd_skill`, `parse_tmd`, `check_tmd`, `convert_tmd`, and `tmd_export_braille`; LSP provides editor-integrated diagnostics and completion.

        ---

        ## 10. AI Composition Methodology: Modular Section-Based Chunking

        Unlike unstructured audio waveforms (e.g. Suno/Udio) or monolithic continuous notation (e.g. monolithic ABC/MusicXML files), TMD is built on **Modular Section-Based Chunking**. This provides critical advantages for AI-assisted music generation:

        1. **Local Context Encapsulation**:
           - Each section (`intro`, `verse`, `chorus`, `A1`, `B1`) is an isolated, self-contained block.
           - When generating, editing, or orchestrating a specific section (e.g. expanding an 8-measure Chorus to 13 orchestral tracks), the AI only needs to focus on that specific section block, avoiding attention decay across long song timelines.

        2. **Error Isolation (No Measure Clock Drift)**:
           - Rhythmic errors or miscalculations within one paragraph block are strictly localized. They do not cascade or offset measure alignment across subsequent sections.
           - The AI can inspect compiler diagnostic messages (e.g. `tmd score.tmd -p`) and fix a single paragraph in isolation.

        3. **Progressive Layering and Orchestration**:
           - Start with a single lead track (`verse:Vocal@|0|`), then layer accompanying instruments into the same section (`verse:CHORD@|0|`, `verse:Bass@|0|`, `verse:Drums@|+2|`) without altering the original melody.

        ---

        ## 11. Human Composition Principles & AI Co-Composing Patterns

        When assisting human composers or generating new arrangements, follow genuine **Human Composition Principles** rather than random note generation or style-collage diffusion:

        ### 1. Motif-Driven Architecture
        - **Establish a Core Motif**: Begin by identifying or asking for the central melodic or rhythmic motif (usually 2 to 4 bars).
        - **Develop, Don't Discard**: Carry the motif across sections through genuine compositional techniques:
          - *Sequence / Transposition*: Repeat the motif on higher or lower scale degrees.
          - *Inversion*: Flip interval directions.
          - *Augmentation & Diminution*: Double or halve rhythmic durations for contrasting sections.
          - *Antecedent-Consequent Phrasing*: Frame phrases as question-and-answer pairs resolving on tonic or dominant degrees.

        ### 2. Voice Leading and Texture Balance
        - Maintain clear roles across tracks:
          - **Melody / Lead**: Clear vocal line or solo instrument.
          - **Counter-Melody**: Secondary line filling pauses in the main melody.
          - **Harmonic Pads & Fillers**: Sustained chords or arpeggiated movement.
          - **Bass Line**: Root notes, inversions, and step-wise walking notes anchoring the harmony.
          - **Rhythm Section**: Metric groove establishing tempo and dynamic drive.

        ### 3. Practical AI Co-Composing Patterns
        AI agents should assist human composers through these distinct collaborative patterns:
        - **Pattern A: Lead-to-Arrangement**: Given a human melody, generate multi-track accompaniment (chords, bassline, percussion).
        - **Pattern B: Motif Continuation**: Given a 2-bar or 4-bar human idea, develop it into a complete structured A/B section.
        - **Pattern C: Re-Harmonization**: Propose alternative chord progressions (e.g., standard pop, secondary dominants, modal mixture, or jazz extensions like `[Cmaj9]`, `[Am7]`, `[6m]`, `[2m7-5]`).
        - **Pattern D: Style Transformation**: Convert a pop/folk lead sheet into multi-part strings, big band brass, or a full symphony orchestra.
        - **Pattern E: Automated Self-Verification & Ear Check Loop**:
          1. **Measure Consistency Check**:
             - **CLI**: Run `tmd check <file.tmd>`.
             - **MCP Tool**: Call `check_tmd({ text })` or `checkTmd({ text })`.
             - **Web Studio**: Check the Problems Panel (`#problems-panel`, `#problems-list`).
             If any measure length discrepancy is reported (e.g. `verse:Piano (line 12, measure 3): Expected 4 units, found 3 units (-1 units)` or undefined section in playback order), immediately inspect the line and adjust rhythm units, ties `-`, or rests `0` until all measures pass.
          2. **Auto-Formatting**: Run `tmd format <file.tmd> -i` to clean up block indentation and spacing.
          3. **Syntax & Structure Verification**: Run `tmd <file.tmd> -p` (or MCP `parse_tmd`) to verify execution flow and track summary.
          4. **Audio Ear Check**: Render audio via `tmd <file.tmd> -w preview.wav` (or Web Studio playback) so the human composer can immediately audition counterpoint, voice leading, and rhythmic balance.

        ---

        ## 12. Contrapuntal Techniques: Canon and Fugue

        Writing contrapuntal and polyphonic forms requires strict temporal synchronization and voice independence. TMD's track offset syntax (`@|+N|`) makes constructing canons and fugues deterministic and token-efficient for AI agents:

        ### 1. Strict Canon with Measure Offsets
        In traditional notation, writing a canon requires manually filling preceding rests in entering voices. In TMD, use `@|+N|` to delay entering voices without padding rest tokens:

        ```tmd
        /* Two-Voice Canon at the Octave, 2 measures delayed */
        canon:Violin1@|0|{
            <4*>
            1 2 3 1 | 3 4 5 - | 5 6 5 4 | 3 - 1 - |
            2 5_ 1 - | - - - - |
        }

        canon:Violin2@|+2|{
            <4*>
            1 2 3 1 | 3 4 5 - | 5 6 5 4 | 3 - 1 - |
            2 5_ 1 - | - - - - |
        }
        ```

        For a **Canon at the Fifth**, transpose the melody by 4 scale degrees (or use `{?+7}` directives) when authoring the follower voice.

        ### 2. Fugue Architecture
        Follow standard classical/baroque fugal exposition principles:
        - **Subject (Dux)**: The primary theme stated alone by Voice 1 (`@|0|`) in the tonic key.
        - **Answer (Comes)**: Voice 2 enters at `@|+2|` or `@|+4|`, transposed to the dominant (5th above / 4th below).
        - **Countersubject**: While Voice 2 plays the Answer, Voice 1 continues with a contrasting counter-melody, maintaining complementary rhythmic motion (e.g., when one voice sustains, the other moves).
        - **Episode**: Modulating passages using fragments of the Subject with motivic sequencing.
        - **Stretto**: In climactic sections, introduce successive voice entries at narrower measure offsets (e.g., `@|+1|` instead of `@|+4|`) before previous statements finish, intensifying dramatic tension.

        """

    /// Standard installation paths for AI agent skills across the system.
    public static var defaultInstallPaths: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [
            home.appendingPathComponent(".codex/skills/tmd"),
            home.appendingPathComponent(".gemini/skills/tmd"),
            home.appendingPathComponent(".gemini/config/skills/tmd"),
            home.appendingPathComponent(".claude/skills/tmd"),
            home.appendingPathComponent(".agent/skills/tmd"),
            home.appendingPathComponent(".agents/skills/tmd"),
        ]
    }

    /// Result of installing the TMD skill.
    public struct InstallResult: Sendable {
        public let targetURL: URL
        public let success: Bool
        public let message: String
    }

    /// Installs the TMD skill into known AI agent skill directories.
    /// - Parameters:
    ///   - customPaths: Optional custom target directory paths. If nil, defaults to `defaultInstallPaths`.
    /// - Returns: List of installation results for each target path.
    @discardableResult
    public static func installSkills(to customPaths: [URL]? = nil) -> [InstallResult] {
        let targets: [URL]
        let isCustom = customPaths != nil
        targets = customPaths ?? defaultInstallPaths
        let fm = FileManager.default
        var results: [InstallResult] = []

        for targetDir in targets {
            if !isCustom {
                let parent = targetDir.deletingLastPathComponent()
                let toolRoot = parent.deletingLastPathComponent()
                guard fm.fileExists(atPath: toolRoot.path) || fm.fileExists(atPath: parent.path)
                else {
                    continue
                }
            }

            do {
                try fm.createDirectory(
                    at: targetDir, withIntermediateDirectories: true, attributes: nil)
                let skillFile = targetDir.appendingPathComponent("SKILL.md")
                try skillMarkdown.write(to: skillFile, atomically: true, encoding: .utf8)
                results.append(
                    InstallResult(
                        targetURL: targetDir, success: true,
                        message: "Installed TMD skill to \(targetDir.path)"))
            } catch {
                results.append(
                    InstallResult(
                        targetURL: targetDir, success: false,
                        message:
                            "Failed installing to \(targetDir.path): \(error.localizedDescription)")
                )
            }
        }

        return results
    }
}
