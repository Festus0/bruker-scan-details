# Bruker Scan Details Package

A small, reusable MATLAB package for extracting Bruker scan metadata from `method` and `acqp` files and writing a clean scan summary to text and tabular outputs.

This is a cleaned-up, more robust package version of a practical lab script originally used to inspect Bruker studies quickly.

## What it does

- scans a Bruker study directory for experiment folders
- reads `method` and `acqp` parameter files
- extracts common metadata such as:
  - acquisition date/time
  - experiment number
  - scan name
  - method name
  - TR / TE / flip angle
  - number of averages / repetitions
  - FOV or voxel size
  - matrix size / slices
  - bandwidth
  - reference power
  - receiver gain
  - inversion time
  - shim mapping status
- returns everything as a MATLAB table
- writes optional `.txt`, `.csv`, `.tsv`, and `.json` outputs
- handles missing fields more gracefully than the original script

## Files included

- `extract_bruker_scan_details.m` — main entry point
- `read_bruker_param_file.m` — robust Bruker parameter parser
- `example_usage.m` — quick examples
- `docs/API_REFERENCE.md` — concise API documentation
- `tests/test_read_bruker_param_file_smoke.m` — starter smoke test

## Basic usage

```matlab
T = extract_bruker_scan_details('/path/to/bruker/study');
```

Write results to a separate folder and add JSON output:

```matlab
T = extract_bruker_scan_details('/path/to/bruker/study', ...
    'OutputDir', '/path/to/output', ...
    'WriteJSON', true);
```

Search recursively below a higher-level folder:

```matlab
T = extract_bruker_scan_details('/path/to/parent', ...
    'Recursive', true, ...
    'Require2dseq', false);
```

## Recommended folder assumptions

The package expects Bruker experiment folders named numerically, for example:

```text
study/
  1/
    method
    acqp
    pdata/1/2dseq
  2/
    method
    acqp
    pdata/1/2dseq
```

By default, only scans containing `pdata/1/2dseq` are included. Disable that behaviour with:

```matlab
'Require2dseq', false
```

## Why this is more robust than the original script

Compared with the original single-use script, this package adds:

- function-based interface instead of hard-coded paths
- input parsing and validation
- graceful handling of missing files and missing parameters
- clearer separation between parsing, extraction, and writing
- output as a MATLAB table for downstream filtering and analysis
- optional CSV / TSV / JSON export
- recursive search mode
- inline documentation and starter tests
- fewer risky constructs than the original parser

## Important implementation notes

### Spectroscopy scans

For methods containing `STEAM` or `PRESS`, the package interprets `PVM_VoxArrSize` as the effective FOV and sets matrix size to `1 x 1 x 1`.

### FOV ordering

FOV is reported as:

```text
Read x Phase x Slice
```

### Datetime parsing

Bruker `ACQ_time` strings can vary across systems and ParaVision versions. The extractor attempts several common formats and leaves the field empty (`NaT`) when it cannot parse the value confidently.

## Example output fields

The returned table contains fields such as:

- `AcqDateTime`
- `AcqDateTimeText`
- `ExpNo`
- `ScanName`
- `Method`
- `TR_ms`
- `TE_ms`
- `FlipAngle_deg`
- `NAverages`
- `NRepetitions`
- `FOV_Read_mm`
- `FOV_Phase_mm`
- `FOV_Slice_mm`
- `Matrix_Read`
- `Matrix_Phase`
- `Matrix_Slice`
- `Bandwidth_Hz`
- `RefPower_W`
- `ReceiverGain`
- `TI_ms`
- `MapShimStatus`
- `IsSpectroscopy`
- `ExperimentPath`

## Extending it

Useful next additions you may want later:

- multi-study batch processing across a full data archive
- automatic HTML or PDF summary reports
- inclusion of subject, nucleus, coil, geometry, orientation, and protocol version fields
- scan duration estimation
- filter options by method name or scan name pattern
- direct comparison between two studies or two scan sets

## Attribution

This package is based on a practical Bruker metadata extraction workflow and has been reorganised into a documented, reusable MATLAB utility.

Acknowledgement is due to **Wilfred Lam (University of Toronto)** for the original style of practical Bruker metadata parsing workflow that inspired this cleaned-up packaging effort.

## License / reuse

Add your preferred license before public release. For internal lab use, keep a short changelog and record the ParaVision versions you have tested against.
