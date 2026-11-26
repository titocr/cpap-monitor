# Synchronized PAP and oximetry viewer — first specification

Status: proposed MVP specification. This document describes a private,
read-only evidence viewer. It does not specify a diagnostic device, automated
titration, or a replacement for OSCAR or polysomnography.

## Product intent

Give one person a fast, trustworthy way to inspect what the PAP machine and
O2Ring recorded at the same time. The viewer should make it easy to move from a
whole-night overview to an individual breath while always preserving the source,
time, and quality of every signal.

The first release answers three questions:

1. What did the PAP machine record?
2. What did the O2Ring record around the same time?
3. Are the two recordings aligned and complete enough to compare?

It does not attempt to explain why an event happened or assign new clinical
meaning to waveform patterns.

## Initial user and operating boundary

- Single user and single private Mac Studio installation.
- Local browser access through the existing private runtime boundary.
- Data remains on the local system.
- Original PAP and O2Ring files remain immutable.
- Import and viewing never change PAP settings, the SD card, OSCAR data, or the
  O2Ring's stored recordings.
- The only currently supported PAP source is the user's ResMed AirSense 11 data.
- The only currently supported oximetry source is the user's Wellue O2Ring VLD
  recording.

## MVP scope

### Inputs

PAP input comes from the verified read-only card mirror, not from screen scraping
OSCAR. Preserve the original EDF files and extract, when present:

- flow rate;
- mask pressure;
- leak rate;
- device-recorded apnea, hypopnea and related event annotations;
- session boundaries and device metadata needed to interpret the recording.

O2Ring input comes from a VLD file downloaded by the existing bounded Bluetooth
tool. Preserve the original VLD file and extract, when present:

- oxygen saturation;
- pulse rate;
- motion;
- signal-quality or invalid-sample indicators available in the format;
- recording boundaries and device metadata.

An unsupported or malformed source file must fail closed with a useful import
error. It must never be partially accepted as a complete recording.

### Night selection

The landing view lists nights in reverse chronological order. Each row shows only:

- local night date;
- PAP recording coverage;
- O2Ring recording coverage;
- duration of overlap;
- alignment state: `verified`, `needs review`, or `not comparable`;
- import warnings, if any.

A night is a display grouping, not an assertion of sleep. Recordings that cross
midnight belong to the date on which the principal PAP session began. The exact
rule must be deterministic and displayed in help text.

### Viewer layout

Use one shared horizontal time axis and vertically stacked tracks:

1. O2Ring SpO2
2. O2Ring pulse rate
3. PAP flow rate
4. PAP mask pressure
5. PAP leak rate
6. PAP device-event markers

Motion and data-quality state are shown as compact overlays on their source
track, not as additional full-height charts. Tracks may be hidden, but their
order remains stable. Measured signals and device-generated event annotations
must be visually distinct.

The default view shows the entire overlapping recording. The viewer supports:

- wheel or gesture zoom centered on the pointer;
- horizontal pan;
- click-and-drag interval selection;
- a reset-to-full-night control;
- preset windows for full night, 30 minutes, 5 minutes and 30 seconds;
- a synchronized crosshair across every visible track;
- an exact timestamp and source value for each track at the crosshair;
- previous and next PAP device-event navigation.

Zooming must reveal the original PAP sampling detail. Downsampling may be used to
render wide time windows, but it must preserve visible extrema and must never
replace the stored source samples. The UI indicates when a rendered series is
downsampled.

### Minimal context, not a dashboard

The viewer header contains only:

- night date;
- recording start and end;
- overlap duration;
- current zoom window;
- alignment state;
- warnings.

There are no scores, grades, recovery estimates, recommendations, or color-coded
good/bad judgments in the MVP. OSCAR remains available for established nightly
summaries and reports.

### Data quality

Missing, invalid, or unavailable data is rendered as a gap. Never interpolate a
line across a meaningful gap or hold the last value in a way that resembles a
new measurement.

The viewer visibly marks:

- O2Ring motion or invalid-signal intervals when the source exposes them;
- missing PAP samples or session gaps;
- periods in which only one device was recording;
- clipping or impossible decoded values;
- uncertain clock alignment.

Tooltips identify the origin of a quality warning. An SpO2 excursion that overlaps
a quality warning remains visible but is not silently presented as trustworthy.

## Time and alignment contract

Time alignment is a product feature, not an implementation detail.

For every source recording, store:

- source-local start and end values exactly as decoded;
- interpreted UTC instants;
- the local UTC offset and time-zone assumption used during import;
- device identity;
- measured or declared device clock offset, when available;
- importer name and version;
- source-file cryptographic hash.

The PAP and O2Ring clocks must never be silently shifted to make curves appear to
match. The viewer calculates an initial alignment from timestamps and classifies
it:

- `verified`: clock provenance is known and overlap is internally consistent;
- `needs review`: comparison is possible but at least one clock assumption is
  uncertain;
- `not comparable`: the recordings do not overlap or the time interpretation is
  invalid.

If manual correction is added, it is an explicit non-destructive display offset
with the original timestamps retained. The UI shows the correction at all times,
records its reason, and provides an immediate reset. Automatic waveform matching
is out of scope for the MVP.

Physiological delay is separate from clock alignment. The MVP does not shift SpO2
to make a desaturation line up with a respiratory event.

## Provenance and repeatability

Every decoded series is traceable to its immutable source file. Re-importing the
same file with the same importer version is idempotent. Reprocessing with a newer
importer creates new derived records or a reproducible migration; it does not
rewrite the claimed contents of the original file.

The application displays source and importer details in a secondary information
panel. A user can export a small machine-readable manifest for a night containing
file hashes, versions, timing assumptions and warnings without exporting the raw
health signals by default.

## Explicitly out of scope

The first viewer does not include:

- Garmin, Pixel Watch, Fitbit, Google Health or sleep-stage data;
- automated apnea, hypopnea, RERA, arousal or flow-limitation detection;
- invented event classes or a combined event-burden index;
- work-of-breathing estimates;
- causal claims about leak, oxygen, pulse or symptoms;
- automatic mask or pressure recommendations;
- PAP setting changes;
- recovery, readiness or sleep-quality scores;
- food, medication, environmental or symptom correlations;
- AI interpretation;
- clinician sharing, cloud accounts or public access;
- multi-user support;
- real-time monitoring or alarms.

The data model may later accept additional time series, but no placeholder tracks
for future sources should clutter the MVP.

## Safety language

The viewer is for personal inspection of device recordings. It does not diagnose
sleep-disordered breathing, confirm sleep or arousals, or determine whether PAP
therapy is effective. Device flags and wearable measurements can be incomplete or
wrong. Concerning symptoms or oxygen readings require appropriate clinical review;
the viewer must not advise a user to change therapy settings.

Safety language should be available from the viewer without occupying the primary
chart area or interrupting ordinary navigation.

## Implementation boundaries

Separate the system into four responsibilities:

1. **Acquisition** copies or downloads an original file without modifying its
   source.
2. **Decoding** converts a supported source into typed samples, annotations and
   quality records while retaining provenance.
3. **Storage** keeps immutable-source metadata and normalized time-series data.
4. **Presentation** queries bounded time windows and renders them without changing
   stored signals.

Decoders must be testable with synthetic fixtures that contain no personal health
data. Real recordings remain outside Git. The browser receives only the bounded
night and time-window data needed for the active view.

No implementation language, charting library or database is selected by this
specification. Those choices should follow a small parser and rendering spike.

## Acceptance criteria

The MVP is acceptable when all of the following are demonstrated end to end:

1. Import one copied AirSense 11 night and one downloaded O2Ring recording without
   modifying either source or OSCAR's data.
2. Re-import both files without creating duplicate recordings or samples.
3. Select the night and see the six specified tracks on one time axis.
4. Move from full-night view to a 30-second interval and see individual PAP breaths.
5. Use a crosshair to read source values and exact timestamps across tracks.
6. Distinguish device-event annotations, measured samples, gaps and quality warnings.
7. See the alignment classification and every time assumption used to produce it.
8. Confirm that no interpolation conceals a deliberately introduced fixture gap.
9. Confirm that a malformed or truncated fixture is rejected without partial data.
10. Confirm that a night can be viewed with PAP-only or O2Ring-only data while being
    labeled as lacking comparison coverage.
11. Verify keyboard access for night selection, track visibility, event navigation,
    zoom reset and the timestamp cursor.
12. Verify that real source data, tokens and device identifiers are absent from Git
    and application logs.

## Later extension points

After the MVP is trustworthy, separate specifications may add:

- manual bookmarks and notes;
- a compact evidence export for a clinician;
- standard oximetry summaries such as ODI and time below thresholds;
- optional wearable sleep-stage context with explicit source labeling;
- longitudinal comparison of user-declared interventions;
- versioned experimental candidate-event detectors with independent validation.

None of these extensions should weaken source provenance, visible uncertainty or
the distinction between measured, device-derived and experimental data.
