# Progress

Plan: Amarok 2/3 feature parity in milestones M0–M8 (see CLAUDE.md for commands).

## M0 — Setup and risk gates ✅
- XcodeGen project (`project.yml`), Makefile, CLAUDE.md.
- Codec xcframeworks embedded by listing the binary products on the app target (fallback 1).
- `--selftest-decoders`: WAV, AIFF, M4A, FLAC, Ogg Vorbis, Opus, MP3, WavPack, Musepack, TTA decode
  and their tags round-trip. APE not generated (SFBAudioEngine 0.14's APE encoder crashes); CAF has
  no tag support. MP3 files written by SFBAudioEngine's LAME encoder end with a truncated frame
  (mpg123 "Error reading the stream" in the last ~70 ms) — encoder artefact, decoders tolerate it.
- `--canary <dir>`: proves the snapshot approach captures NSTableView, SwiftUI (Text/Image/Canvas/List)
  and WKWebView.
- Package resolution needs `-packageAuthorizationProvider netrc` (the Keychain provider hangs).

## M1 — Core library ✅
- GRDB schema v1, scanner (incremental, moves keep statistics, unreachable roots kept), Amarok query
  language → SQL + in-memory, collection level queries, CoverStore (custom → embedded → folder), LRC,
  playlist model/proxy/navigators, playlist files, organize patterns, FolderWatcher, synthetic 20k DB.
- SFBAudioEngine only writes ID3 TDRC for full ISO timestamps; TagWriter writes mid-year timestamps
  for ID3 formats.
- Grouping queries use indexed folded key columns (`artistKey`, `albumArtistKey`, `genreKey`,
  `composerKey`).

## M2a — Playable slice ✅
- `LocalAudioEngine` (SFBAudioEngine) with the gapless bridge, EQ node and analyzer tap hook;
  `StreamEngine` (AVPlayer) for streams; `PlayerController` state machine, statistics recording,
  Now Playing / media keys, Dock menu.
- `make test-engine`: gapless chaining, stale "upcoming" ignored, 44.1 → 48 kHz advance, EQ and tap
  survive format changes, seeking. Silenced with the player's own output volume.
- `make snapshot` seeds the fixture library, plays silently through `PlayerController` (play, Next,
  queue honoured) and writes window / pane PNGs and `layout.json`.

## M2b — Playlist pane ✅
- One table row per item; album header drawn in the group's first row. Layouts are data
  (Default, No Grouping, No Grouping (Single Line), Verbose) in Playlist › Playlist Layouts.
- Sort breadcrumb (multi-level, Shuffle), progressive search (Previous/Next, field preferences,
  Show Only Matches, red when nothing matches), bottom bar (Clear, Save/Export, Undo, Redo, Show
  Active, Track Progression + Favor, length summary with queue tooltip).
- Drag to reorder (only in source order), drops from the collection and Finder (folders and
  playlist files expanded), Pop-Up Dropper over the Context pane, queue badges, stop-after,
  context menu, Delete / Return / middle-click, Edit › Undo falls through to playlist undo.
- The current playlist, active track, queue, stop-after and position are saved in `app_state` and
  restored at launch (playback resumes when "resume playback" is on and it was playing).
- Placeholders until their milestones: Context pane shows only Current Track (M3); tag editor,
  Organize Files, cover fetching, Edit Filter builder (M4); Playlists / Files / Internet / Podcasts
  pages and the Bookmark Manager (M5, M7).

## M2c — Window chrome ✅
- Track-label carousel (slide animation, drag past 1/5 to skip), volume dial, position markers on the
  seek slider (`bookmark` table), time labels that swap on click.
- Media Sources breadcrumb with bookmark menu and the category home page; collection Sort Options
  (presets and per-level menus) and filter presets.
- View menu pane toggles, Lock Layout (title bars when unlocked), Main / Slim Toolbar, Reset Layout,
  Full Screen; first-run collection folder prompt, Open With / Dock drops, Dock menu, window title.
- Snapshot variants: expanded collection, unlocked layout with slim toolbar, Media Sources home.
## M3 — Context view ✅
- `HTTPClient`: fixed User-Agent, per-host spacing (MusicBrainz 1 req/s), 429/503 retries with
  Retry-After, on-disk cache with per-host lifetimes, `StubURLProtocol` for tests and snapshots.
- `LRCLIBClient` (exact lookup, then search within ±2 s, synced preferred), `LyricsService`
  (user → tag → LRCLIB, user text never overwritten), `WikipediaClient` (MusicBrainz → Wikidata
  sitelink for artists/composers, search otherwise; `action=parse` HTML).
- Applet framework: scrolling column of applets with headers (settings popover, collapse),
  drag-to-resize, tab bar (click to scroll, drag to reorder), Configure Applets strip; enabled
  order, heights and collapsed state persist.
- Applets: Current Track (rating, statistics; recently added albums when stopped), Albums (current
  artist, expandable, drag/double-click to the playlist), Lyrics (synced highlight and auto-scroll,
  edit/save/clear, font size), Wikipedia (Artist/Composer/Album/Track, in-applet links with
  Back/Forward, language setting), Analyzer (block bars with fade bars; tap only while shown).
- Snapshot runs use canned lyrics / Wikipedia responses and capture the whole applet column.
## M4 — Library management ✅
- Edit Track Details: Summary (statistics, rating), Tags (multi-track editing with "Various",
  Per Track with Previous/Next, Guess Tags from Filename, MusicBrainz recording lookup), Lyrics,
  Labels. Writes go through `TrackEditor` (temp copy + swap) and `CollectionScanner.refresh`, so
  ids, statistics and date added survive; playlist items and the playing track update.
- Ratings from the collection and playlist context menus (half stars, several tracks at once);
  optional FMPS rating / play count written into files.
- Covers: Fetch Cover (Cover Art Archive via MusicBrainz releases, then iTunes, choose from
  candidates), Display / Set Custom / Unset, Cover Manager (filter, search, Fetch Missing Covers).
- Organize Files: pattern presets and tokens, options, live preview with conflict marking, moves
  update the collection and playlist, emptied folders are removed. Move to Trash and permanent
  Delete (with confirmation).
- Edit Filter dialog builds conditions (field, operator, value, negate; all/any) into filter text.
- Import Statistics from Apple Music (exported Library.xml): matched by path, then tags; play
  counts and dates only grow, ratings fill gaps unless replacing is chosen.
- Snapshot run captures the tag editor, Organize Files, Edit Filter and Cover Manager.
## M5 — Playlists ✅
- Media Sources › Playlists has three pages:
  - Saved Playlists: playlists stored in Amamac plus playlist files found in the collection
    folders. Replace, Add, Queue, Rename, Export As, Delete, Import, and Copy to Saved Playlists.
    The playlist bottom bar's Save writes here.
  - Dynamic Playlists: biases (Random, Match All/Any, Not, Partition, If/Else, Search, Album
    Play, Quiz Play) in a recursive editor, six presets, Previous/Upcoming counts, Allow
    duplicates. Dynamic mode trims played tracks, tops up the upcoming ones on every track change,
    forces Standard progression and resumes after relaunch. A banner above the playlist offers
    Repopulate and Turn Off.
  - Automated Playlist Generator: constraint tree (Match Tags, Duration, Playlist Length, Total
    Size, Prevent Duplicates, Spread Artists, Checkpoint, with strength and all/any groups) solved
    by simulated annealing. Presets can be saved; results are added or replace the playlist.
- Files browser: Back, Forward, Up, Home, Reload, a folder path menu, a filter, double-click to
  enter folders or add files, context menu and dragging into the playlist. The last folder is
  remembered.
- Edit Queue (⌃⌥U): reorder by dragging or Move Up/Down, Dequeue, Clear Queue.
- Bookmark Manager: position markers and saved views, with Go To, Rename, Copy Link and Delete.
  The Media Sources bookmark button offers "Bookmark This View" and the saved views.
- `amamac://navigate/position?track=ID&pos=SECONDS`, `amamac://navigate/collection?filter=…&levels=…`
  and `amamac://navigate/<category>?path=…` open from other apps, bookmarks and the manager.
- The four built-in playlist layouts were already in place from M2b.
- Snapshot run checks dynamic mode (5 previous, 10 upcoming), the generator and a collection link,
  and captures the Playlists pages, the Files browser, the Queue Editor and the Bookmark Manager.
## M6 — Audio extras ✅
- Equalizer (Tools › Equalizer…, ⌥⌘E): on/off, preamp and 10 bands (29 Hz–15 kHz, ±12 dB),
  Amarok's 19 preset names with Amamac's own curves, Manual that remembers hand-made settings,
  saved user presets, Flat. Applied at launch; band bypass keeps ReplayGain working when off.
- ReplayGain Off/Track/Album with pre-amp, a gain for untagged tracks and peak limiting. Changes
  apply to the playing track at once and to the queued gapless track.
- Fade out on stop and pause with an adjustable duration. Fades can be cancelled: resuming or
  starting another track during a fade restores the volume and the pending stop/pause never runs
  (this was a real bug before).
- Output device choice (System Default or any output device by UID) for both the file engine and
  streams; follows device changes and falls back to the default when a device disappears.
- Settings window (⌘,) with a Playback page: output device, resume on start, fading, ReplayGain
  and the three seek steps. Further pages arrive in M8.
- Tests: preset sanity and headroom, preset round trip, ReplayGain fallback and peak limiting, and
  an engine test for fade cancellation. Snapshots of the Equalizer and the Playback settings.
## M7 — Internet ✅
- Internet Radio (Media Sources › Internet) from radio-browser.info: a mirror is picked from the
  directory's server list, then Favorites, Top, Genres, Countries and Search. Stations show logo,
  tags, country and a codec badge; Ogg, Opus and FLAC streams (which macOS's streaming engine
  can't play) are hidden by default and shown dimmed when included. Play, Add, Replace, star as
  favourite (stored in the database), open homepage, copy the stream address. Playing a station
  reports the click to the directory, as its ranking expects.
- Podcast Directory: iTunes Search for podcasts with Subscribe buttons.
- Podcasts page: subscriptions with artwork and new-episode badges, expandable episode lists,
  an info pane with the plain-text description, Add Podcast (feed address), Update All,
  Import/Export OPML, per-channel settings (automatic updates, download policy, keep N
  downloads), Download / Delete Download / Show in Finder, Mark as Played / New, Unsubscribe
  (optionally deleting downloads). Downloads show progress in the row and in the Media Sources
  strip and go to ~/Music/Podcasts/<podcast>.
- An hourly update (configurable) checks channels with automatic updates and downloads new
  episodes where the channel asks for it.
- Feeds are parsed with FeedKit (RSS with iTunes tags, and Atom enclosures). A subscription marks
  only the newest episode new; updates add unseen episodes as new.
- Tests: mirror choice and codec flags, favourites round trip, subscribe/update/download/prune
  against a stubbed feed, the podcast directory, and OPML export/parse (including nested
  outlines). The snapshot run checks radio, the directory, a subscription and a download.
## M8 — Desktop integration and polish ✅
- Settings window (⌘,) with seven pages: General (menu bar icon, playlist behaviour, sleep),
  Local Collection (folders with per-folder watching, update and rescan), Metadata (automatic
  cover fetching, statistics in files, Apple Music import, Wikipedia language), Playback (M6),
  Notifications (OSD and Notification Center), Internet (podcast schedule and folder, the online
  services used, clearing the web cache) and Shortcuts (global shortcut recorders with defaults).
- On-screen display: a non-activating panel showing cover, title, artist/album, rating and length
  on track changes, plus pause/stop, volume, mute, rating and stop-after messages. Duration, text
  size and colour, translucency, screen, hiding during full-screen apps, and a draggable preview
  to place it. (The snapshot run caught a sizing bug that made it 0×0; fixed.)
- Menu bar icon: click shows or hides the window, right-click opens playback controls, scrolling
  changes the volume, middle-click pauses, tooltip shows the track.
- Global shortcuts (KeyboardShortcuts): ⌃⌥P play/pause, ⌃⌥←/→ previous/next, ⌃⌥=/− volume,
  ⌃⌥M mute, ⌃⌥O show OSD, ⌃⌥1–5 rate, ⌃⌥⇧V stop after current, ⌃⌥A add media; Stop unassigned.
- Optional Notification Center banners (with cover) while Amamac is in the background; a sleep
  assertion while playing and pause before sleep; "start playing when adding while stopped",
  "keep the playing track in view" and "fetch missing covers" now do what they say.
- App icon drawn by `scripts/make-icon.swift`: an original loudspeaker on coral, chosen from six designs
  (`make icon`; `swift scripts/make-icon.swift --preview DIR` renders all of them side by side).
- Neon-orange accent (`AccentColor` asset, also the global accent colour; `NSColor.amamacAccent` for
  custom drawing): play button, seek bar, volume dial, playing row, Analyzer and highlights.
- `make dmg`: Release build in a compressed disk image with an Applications shortcut and volume icon.
- About panel, Help window (layout, filter syntax, keys), Diagnostics (copyable report) and
  Acknowledgements; THIRD_PARTY_NOTICES.md generated from the packages' license files
  (`make notices`) and bundled in the app; README.md.
- Performance pass on 20,000 tracks (`make perf`, Debug build, this Mac):

  | Operation | Time |
  |---|---|
  | Collection top level / expand 5 artists | 43 ms / 17 ms |
  | Collection filter (“night”, `rating:>3 year:>1990`) | 48 ms / 36 ms |
  | Load 20,000 tracks with statistics | 208 ms |
  | Replace playlist with 20,000 items (incl. table) | 110 ms |
  | Sort by artist, album / clear | 87 ms / 38 ms |
  | Remove 5,000 items / undo | 58 ms / 61 ms |
  | Save / restore session | 47 ms / 348 ms |

  Random Albums with Favor rebuilt its album index on every step (≈10 ms per advance); it is now
  cached until the playlist changes (50 advances: 480 → 28 ms), and Favor now weights albums too.

## Refactor — modules ✅
- The core moved into the local package `Packages/AmamacKit` and was split into eleven modules
  (Base, Models, Query, Database, Library, Playlist, Dynamic, Playback, Web, Podcasts,
  TestSupport) whose imports the compiler checks. Cycles inside the old core were broken first:
  `PlaylistItem` and the file formats moved to Models, SQL generation to Database, `SplitMix64` and
  the duplicated hashing, XML and time helpers to Base.
- The app no longer runs SQL or imports GRDB; `LibraryDatabase.writer` is package-only and the app
  uses named methods and `StatisticsStore`.
- `AppEnvironment.shared` and `AppDelegate.shared` are gone. `AppDelegate` keeps the lifecycle;
  menu commands live in `App/Commands` controllers, Now Playing and session saving in their own
  controllers, navigation behind `AppRouter`, shared actions in `LibraryActions`, and the stores
  are built once. Grab-bag files were split per feature and shared UI pieces moved to `Shared/`.
- Debug runners and TestSupport are compiled only in Debug; the Release binary contains none of them.
- Behaviour, UI, data format and settings are unchanged: the schema and cache-name tests pin the
  persisted formats, and the snapshot run gained a check that all menu commands still reach their
  controllers.


## 0.1.3 — Lyrics removed, analyzer styles
- Lyrics are gone: the applet, LRCLIB client, lyrics service, LRC parser, the Lyrics tab of Edit
  Track Details, the `lyrics:` filter field and reading lyrics from tags. LRCLIB answered
  "503 ServerOverloaded" for every track it didn't hold exactly. Migration `v2` drops the `lyrics`
  table; `v1` is unchanged and its schema is still pinned, next to the new schema.
- Analyzer styles: Block (Amarok's, unchanged), Neon bars (the new default), Mirror, Halo (album cover
  ringed by turning rays, with spectrum wings), Aurora (curves with fading echoes), LED matrix and
  Waterfall (scrolling spectrogram). Palettes: Neon, Accent, Ice, Mono. Pick them in the applet's
  settings or by right-clicking it. Bar physics (`SpectrumDynamics`) and frame history
  (`SpectrumHistory`) moved into `AmamacPlayback/Analyzer` with tests; each style is one renderer in
  `Context/Applets/Analyzer/Renderers`. Halo stops turning under Reduce Motion.
- The snapshot checks that every style's bars rise and fall with a playing tone, then captures each
  style from a made-up music-like spectrum (`context-analyzer-<style>.png`, 2×) and the settings
  (`context-analyzer-settings.png`).

## 0.1.4 — Security review
A review of everything that reads outside data (network, files, links) and of the build. Nothing
let outside data run code or read files, but these were fixed, each with a test:
- **Crashes**: a session holding one collection track twice crashed every launch;
  `Retry-After: nan` from any server trapped in `Task.sleep`; huge numbers in date filters (which
  `amamac://` links carry), M3U/PLS durations, feed and tag durations overflowed; a file or link
  that launched Amamac arrived before the environment existed.
- **Organize Files** can no longer move files outside the collection folder (a slash hidden
  behind a combining mark, `%initial%`, `%folder%`, symbolic links); case-only renames and
  duplicate names no longer trash files; emptied folders stop at the collection root.
- **Podcasts**: only http(s) enclosures; downloads keep a media extension, are quarantined, never
  replace an existing file and are size-limited.
- **HTTP**: no https→http redirects, 16 MB responses / 4 GB downloads, two-minute request limit,
  URLs built from server values can't crash, expired cache entries pruned at launch.
- **Playlists**: nested playlists read once (a self-listing playlist multiplied into millions of
  reads), 16 MB / 50 000 entry limits, linear ASX parsing, only audio files and http(s) streams,
  single-line M3U/PLS export, XML-safe XSPF/ASX.
- **App**: Wikipedia view without JavaScript and without self-started navigations; drops, links
  and "Open Website" accept only http(s) or files; a `files` link no longer changes the start
  folder; folder covers must be regular files; the watcher skips hidden folders; the scanner
  matches roots case-sensitively.
- **Build**: hardened runtime with one entitlement, `disable-library-validation` (the codec
  frameworks are ad-hoc signed without a Team ID, which library validation rejects at launch);
  Release without `get-task-allow`; builds use only the versions in `Package.resolved`. New
  helpers in AmamacBase: `SafeNumbers`, `PathComponent`, `Paths`, `URL.isWebURL`,
  `String.singleLine`.
- Not done: App Sandbox (needs security-scoped bookmarks for every folder; its own project).

## 0.1.5 — Crossfade
- **Settings › Playback › Fading**: "Crossfade between tracks" (off by default), its duration
  (1–12 s, default 5 s) and "Don't crossfade within an album" (on), so live albums, DJ mixes and
  classical keep flowing.
- Only a track that plays to its end crossfades; Next, Previous and double-click switch at once.
  Streams, "Stop after this track" and tracks too short for the fade (half of either track, at
  least 1 s) stay gapless.
- **Engine**: SFBAudioEngine's player plays one track at a time and queues the next only ~0.4 s
  before the end, so the local engine now has two decks (each a player with its own equalizer and
  ReplayGain). `Crossfader` watches the playing deck on its own queue, starts the next track on the
  other deck and ramps both with an equal-power curve that follows the new track's position, so
  Pause holds it; seeking and Stop finish it. The new deck's now-playing event takes the gapless
  path in `PlayerController`, so the old track counts as played and the playlist follows.
- Fixed in passing: decoders canceled by a skip left stale entries in the bridge.
- Tests: `CrossfadeTests` (policy, fade length, curve); engine tests for overlap timing, steady
  loudness, pause, seek, stop, gapless fallback and stale tracks; a snapshot crossfade check
  through the player. `PlaybackSettingsView` moved to its own file.

## 0.1.6 — First public release
- **License**: Amamac is MIT-licensed (`LICENSE`, "The Amamac contributors"). The app bundles the
  license, Help › Acknowledgements shows it above the third-party notices, and the About panel
  says so. `make notices` adds an intro line and strips CR line endings from upstream licenses.
- **MC Chops**, the mascot: a pink rock-and-roll pig with a handlebar mustache and an electric
  guitar, hand-written SVG in `docs/images/mascot/` (full body, dark-background variant, round
  badge). `make mascot` renders the PNGs and the 1280×640 social preview with macOS's own SVG
  renderer. He isn't in the app.
- **README** for GitHub: header, light/dark screenshots, features, install and build notes.
  `make screenshots` renders them from `ShowcaseLibrary` (AmamacTestSupport): six made-up albums
  with drawn covers and silent tracks, played in snapshot mode with `AMAMAC_SNAPSHOT_SHOWCASE=1`.
- **Snapshot mode**: the appearance is set before the main window exists (dark captures had
  light header bands), visual-effect areas are flattened onto the window colour, and web views
  are clipped to their visible part.
- **Engine**: a released `Deck` keeps its player alive for a second, since SFBAudioEngine's event
  thread can hold the last reference and a player destroyed on its own event thread aborts
  (`make test-engine` crashed in about half of its runs; the app keeps one engine and wasn't hit).
- **Repo**: `.gitignore` covers SwiftPM, editor and scratch files; a bug report issue form.

## 0.1.7 — Clean joins, calls, auto-advance, a new tag editor
- **Joins between tracks** (the noise "sometimes, when one ends and another starts"): every track
  now enters the player through `PlaybackDecoder`, which converts it to one fixed format (float
  stereo at the output's rate, more channels kept) with mastering-quality sample-rate conversion
  and applies ReplayGain in the samples. SFBAudioEngine therefore never stops, rebuilds and
  restarts its engine between albums of different rates, and the gain changes on the exact
  sample of the join instead of a few blocks late through the EQ. The next track's file is opened
  ahead of time on a background queue, so nothing is read at the join. Crossfades under 0.5 s
  join gaplessly instead.
- **Auto-advance**: a decoding abort (a read error, a truncated last frame) now ends the track
  like a normal end instead of leaving playback silent in "playing"; an error in the last half
  second counts as the end. A next track that can't be opened is skipped (up to five in a row)
  instead of stopping playback; a crossfade whose new track hasn't played after 2 s hands back to
  the old one. `PlaybackWatchdog` notices playback that stopped without an event and moves on
  (near the end) or restarts the track where it was. A run of broken files stops after five
  (the error counter used to reset at every track). The playlist carries on when "Show Only
  Matches" hides the playing track.
- **Calls and output changes**: `AudioRouteMonitor` replaces the raw device listener, which
  raced SFBAudioEngine's own handling of the same change. It follows devices, the default output
  and input, the playing device's rate, channels and presence, and other apps recording (Core
  Audio's per-process input state), and collapses each burst into one `AudioRoute`. After a
  change both decks move together (a failed switch used to leave a deck on no device at all) and
  each deck's mixer → output format is checked again, so audio doesn't stay mono or at a call's
  low rate. Engine failures (`outputFailed`) restart the same track at the same place instead of
  skipping it. **Settings › Playback › "Pause during calls"** (on) pauses while another app uses
  the microphone and resumes once the route has settled, unless Play, Pause or Stop was pressed
  meanwhile (`CallPausePolicy`).
- **Help › Diagnostics** shows the audio route and the last 100 playback events
  (`PlaybackEventLog`, also in the unified log as `local.amamac`/`engine`).
- Tests: `PlaybackDecoderTests`; engine tests for the exact gain at the join, format changes
  without engine restarts, LAME MP3 chains, seeking through conversion, unreadable next tracks
  (gapless and crossfading), stale output formats and configuration changes mid-fade, output
  failures, both decks following the device; unit tests for the watchdog, event log, call policy
  and route monitor. `make snapshot` plays a 44.1/48/96 kHz FLAC + LAME MP3 chain through the
  player, gapless and crossfading, and fails on any recovery or early end. `EngineEventRecorder`
  keeps the event stream alive across waits that time out.
- `PlayerController` is split into `+Events`, `+Output` and `+Statistics`.
- **Tag editor** (`Dialogs/TagEditor/`, logic in `TagEditSession` in AmamacLibrary): track and
  disc numbers with totals, release and original dates kept at the precision given
  (`ReleaseDate`: `1998`, `1998-03`, `1998-03-12`, timestamps, `12/03/1998`), grouping, ISRC
  and the four sort names under More; autocomplete for artist, album artist, album, composer and
  genre (`LibraryDatabase.distinctValues`); Number Tracks (per disc, with "of N"; the disc total
  is left alone); a cover well (drop, paste, Choose…, Remove; images up to 20 MB, anything but
  JPEG and PNG stored as PNG); an editable play count on Summary (`StatisticsStore.setPlayCount`,
  library only); ⌘S, a prompt before closing with unsaved changes, and a shout-out to anditron.
  MusicBrainz lookups keep the full date and the track count. Tabs are a segmented control, and
  Save & Close uses a darker orange so its label stays readable.
- **Data loss fixed**: SFBAudioEngine drops an ID3 date (TDRC) unless it is a full timestamp, so
  editing any field of an MP3, WAV or AIFF whose date was `1998` or `1998-03-12` erased the date.
  `AmamacTagLib` (Objective-C++ over the TagLib SFBAudioEngine already links) now writes the
  exact date back, plus TDOR, the MP4 date, `ORIGINALDATE` and the MP4 ISRC. Amamac's old
  `yyyy-07-01T12:00:00Z` workaround is gone and such dates read as a year.
- **Migration v3** adds release date, original date, grouping and ISRC, filling the release date
  from the year. Libraries keep year-only dates until a file is read again (an edit or Tools ›
  Full Rescan). `TagIO.swift` is split into `TagChanges`, `TagReader` and `TagWriter`; a NaN
  rating or huge play count in a tag no longer crashes the reader.
- Tests: tag round trips for flac, ogg, opus, m4a, mp3, wav and aiff (totals, dates at each
  precision, original date, grouping, ISRC, sort names, a foreign date surviving a title edit,
  the play count staying out of the file), `ReleaseDateTests`, `TagEditSessionTests`, migration
  v3 in `PersistedFormatTests`. `make snapshot` edits and saves an MP3 through the editor and
  captures it for one track, several tracks and Summary.

## 0.1.8 — Songs and Library Radio
- **Playback sources**: the player plays from the playlist, the Songs list or Library Radio
  (`PlaybackSource` in AmamacPlaylist, each its own model, proxy and navigator), so gapless
  joins, crossfades, ReplayGain, statistics, Next/Previous and the watchdog work the same for
  all three. Next and the end of a track stay in the current source; the queue belongs to the
  playlist. A "Playing from Songs / Library Radio" banner above the playlist has Show and Back to
  Playlist. The session saves the source, the track and the position, and "resume playback"
  carries on from Songs or the radio (`PlaybackResume`; old sessions still load).
- **Songs applet** (`Context/Applets/Songs/`): every collection song in one table with a header,
  as in iTunes. Click a header to sort, again to reverse; right-click it to choose columns
  (order, widths and the sort are remembered, Album Order goes back to album order). A
  Genre/Artist/Album column browser narrows the list (a genre narrows the artists and albums, an
  artist the albums; double-click plays the selection), and the search field takes the
  Collection's filter language. Double-click or Return plays from that row and leaves the
  playlist alone; playback carries on down the list until paused. Shuffle (no repeats until the
  list has played) and Repeat (Off, All, One) belong to the list. The row menu has Play, Add to
  Playlist, Replace Playlist, Queue, Rating, Edit Track Details, Organize Files, Show in Finder
  and Move to Trash; rows drag like collection tracks. When Songs is the only expanded applet it
  fills the pane. `SongList` builds the list (sorting with the playlist's column comparators,
  ties by album artist, album, disc and track).
- **Library Radio** (top of Internet › Internet Radio): the whole collection at random, endlessly,
  from its own source, with what plays now and next, Play/Stop and Skip. It keeps five played
  songs for Previous and ten coming up (`DynamicWindow`, shared with dynamic playlists), passes
  over folders that aren't connected, and repeats nothing until most of the library has played,
  also across relaunches (`RadioCycle`, saved by `LibraryRadioStore`).
- Tests: `SongListTests`, `LibraryRadioTests` (`RadioCycle`, `DynamicWindow`, the pool with
  unreachable folders and untidy folder paths), the session's backward compatibility in
  `PersistedFormatTests`. `make snapshot` checks the Songs applet (row count, sorting, the genre
  browser, search, playing from a row with the playlist unchanged, Next following the list,
  Shuffle and Repeat) and Library Radio (starting, the playlist unchanged, five back and ten
  ahead, no repeats over three skips), and captures both.
