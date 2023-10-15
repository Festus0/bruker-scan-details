# API Reference

## `extract_bruker_scan_details`

Primary entry point. Returns a MATLAB table of scan metadata and optionally writes reports.

### Core columns
- `AcqDateTime`, `AcqDateTimeText`
- `ExpNo`
- `ScanName`
- `Method`
- `TR_ms`, `TE_ms`, `FlipAngle_deg`
- `NAverages`, `NRepetitions`
- `FOV_Read_mm`, `FOV_Phase_mm`, `FOV_Slice_mm`
- `Matrix_Read`, `Matrix_Phase`, `Matrix_Slice`
- `Bandwidth_Hz`
- `RefPower_W`
- `ReceiverGain`
- `TI_ms`
- `MapShimStatus`
- `IsSpectroscopy`
- `ExperimentPath`

## `read_bruker_param_file`

Low-level Bruker parameter parser used by the main extraction function.
