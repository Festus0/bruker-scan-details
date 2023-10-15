function T = extract_bruker_scan_details(rawDataPath, varargin)
%EXTRACT_BRUKER_SCAN_DETAILS Extract Bruker scan metadata into a table/report.
%
% T = EXTRACT_BRUKER_SCAN_DETAILS(rawDataPath)
% T = EXTRACT_BRUKER_SCAN_DETAILS(rawDataPath, 'Name', value, ...)
%
% Description
% -----------
% Scans a Bruker study directory (or a directory containing multiple Bruker
% experiment folders), reads metadata from each experiment's 'method' and
% 'acqp' files, and returns a MATLAB table of scan details. Optional text,
% CSV, TSV, and JSON reports can also be written.
%
% This package is intended as a more robust, reusable version of an
% originally practical lab script for quickly listing Bruker scan details.
%
% Required input
% --------------
% rawDataPath : char|string
%     Path to a Bruker study directory that contains numeric experiment
%     folders (e.g. 1, 2, 3, ...).
%
% Name-value options
% ------------------
% 'OutputDir'        : folder to write reports into (default = rawDataPath)
% 'StudyName'        : label used in report headers (default = folder name)
% 'Recursive'        : true/false, search nested folders for experiments
%                      (default = false)
% 'Require2dseq'     : true/false, only include scans with pdata/1/2dseq
%                      (default = true)
% 'WriteText'        : true/false, write scan_details.txt (default = true)
% 'WriteCSV'         : true/false, write scan_details.csv (default = true)
% 'WriteTSV'         : true/false, write scan_details.tsv (default = false)
% 'WriteJSON'        : true/false, write scan_details.json (default = false)
% 'TextFilename'     : text report filename (default = 'scan_details.txt')
% 'FilePrefix'       : prefix added to all output files (default = '')
% 'SortBy'           : 'datetime' | 'expno' | 'scan_name' (default 'datetime')
% 'Verbose'          : true/false, print progress (default = true)
%
% Output
% ------
% T : MATLAB table with one row per scan.
%
% Example
% -------
% T = extract_bruker_scan_details('/path/to/study', ...
%     'OutputDir', '/path/to/output', ...
%     'WriteJSON', true, ...
%     'Recursive', false);
%
% Notes
% -----
% - FOV order is reported as Read x Phase x Slice.
% - For spectroscopy methods (e.g. STEAM/PRESS), voxel dimensions are used
%   in place of image FOV, and matrix size is set to 1x1x1.
% - Missing parameters are handled gracefully where possible.
%
% See also: READ_BRUKER_PARAM_FILE, EXAMPLE_USAGE

    ip = inputParser;
    ip.FunctionName = mfilename;
    addRequired(ip, 'rawDataPath', @(x) ischar(x) || isstring(x));
    addParameter(ip, 'OutputDir', '', @(x) ischar(x) || isstring(x));
    addParameter(ip, 'StudyName', '', @(x) ischar(x) || isstring(x));
    addParameter(ip, 'Recursive', false, @(x) islogical(x) || isnumeric(x));
    addParameter(ip, 'Require2dseq', true, @(x) islogical(x) || isnumeric(x));
    addParameter(ip, 'WriteText', true, @(x) islogical(x) || isnumeric(x));
    addParameter(ip, 'WriteCSV', true, @(x) islogical(x) || isnumeric(x));
    addParameter(ip, 'WriteTSV', false, @(x) islogical(x) || isnumeric(x));
    addParameter(ip, 'WriteJSON', false, @(x) islogical(x) || isnumeric(x));
    addParameter(ip, 'TextFilename', 'scan_details.txt', @(x) ischar(x) || isstring(x));
    addParameter(ip, 'FilePrefix', '', @(x) ischar(x) || isstring(x));
    addParameter(ip, 'SortBy', 'datetime', @(x) any(strcmpi(string(x), ["datetime","expno","scan_name"])));
    addParameter(ip, 'Verbose', true, @(x) islogical(x) || isnumeric(x));
    parse(ip, rawDataPath, varargin{:});
    opts = ip.Results;

    rawDataPath = char(rawDataPath);
    if ~isfolder(rawDataPath)
        error('extract_bruker_scan_details:PathNotFound', ...
            'Input directory not found: %s', rawDataPath);
    end

    if strlength(string(opts.OutputDir)) == 0
        outputDir = rawDataPath;
    else
        outputDir = char(opts.OutputDir);
    end
    if ~isfolder(outputDir)
        mkdir(outputDir);
    end

    if strlength(string(opts.StudyName)) == 0
        [~, studyName] = fileparts(rawDataPath);
    else
        studyName = char(opts.StudyName);
    end

    experiments = find_experiments(rawDataPath, logical(opts.Recursive), logical(opts.Require2dseq));
    if isempty(experiments)
        warning('extract_bruker_scan_details:NoExperiments', ...
            'No Bruker experiment folders were found in %s', rawDataPath);
        T = table();
        return;
    end

    rows = repmat(make_empty_row(), numel(experiments), 1);
    nValid = 0;

    for i = 1:numel(experiments)
        expPath = experiments(i).path;
        expNo   = experiments(i).expno;
        if opts.Verbose
            fprintf('[%d/%d] Reading experiment %d: %s\n', i, numel(experiments), expNo, expPath);
        end

        methodFile = fullfile(expPath, 'method');
        acqpFile   = fullfile(expPath, 'acqp');

        try
            method = read_bruker_param_file(methodFile);
        catch ME
            warning('extract_bruker_scan_details:MethodReadFailed', ...
                'Failed reading method file for exp %d (%s): %s', expNo, expPath, ME.message);
            method = struct();
        end

        try
            acqp = read_bruker_param_file(acqpFile);
        catch ME
            warning('extract_bruker_scan_details:AcqpReadFailed', ...
                'Failed reading acqp file for exp %d (%s): %s', expNo, expPath, ME.message);
            acqp = struct();
        end

        nValid = nValid + 1;
        rows(nValid) = populate_row(expPath, expNo, method, acqp);
    end

    rows = rows(1:nValid);
    T = struct2table(rows, 'AsArray', true);

    switch lower(char(opts.SortBy))
        case 'datetime'
            T = sortrows(T, {'AcqDateTime','ExpNo'}, {'ascend','ascend'});
        case 'expno'
            T = sortrows(T, 'ExpNo', 'ascend');
        case 'scan_name'
            T = sortrows(T, {'ScanName','ExpNo'}, {'ascend','ascend'});
    end

    prefix = char(opts.FilePrefix);

    if opts.WriteText
        write_text_report(T, fullfile(outputDir, [prefix char(opts.TextFilename)]), studyName);
    end
    if opts.WriteCSV
        writetable(T, fullfile(outputDir, [prefix 'scan_details.csv']));
    end
    if opts.WriteTSV
        writetable(T, fullfile(outputDir, [prefix 'scan_details.tsv']), 'FileType', 'text', 'Delimiter', '\t');
    end
    if opts.WriteJSON
        write_json_report(T, fullfile(outputDir, [prefix 'scan_details.json']), studyName);
    end
end

function experiments = find_experiments(rootDir, recursiveFlag, require2dseq)
    experiments = struct('path', {}, 'expno', {});
    if recursiveFlag
        listing = dir(fullfile(rootDir, '**'));
    else
        listing = dir(rootDir);
    end

    k = 0;
    for i = 1:numel(listing)
        d = listing(i);
        if ~d.isdir
            continue;
        end
        name = d.name;
        if strcmp(name, '.') || strcmp(name, '..')
            continue;
        end
        if isempty(regexp(name, '^\d+$', 'once'))
            continue;
        end

        expPath = fullfile(d.folder, d.name);
        hasMethod = isfile(fullfile(expPath, 'method'));
        hasAcqp   = isfile(fullfile(expPath, 'acqp'));
        has2dseq  = isfile(fullfile(expPath, 'pdata', '1', '2dseq'));

        if hasMethod && hasAcqp && (~require2dseq || has2dseq)
            k = k + 1;
            experiments(k).path = expPath; %#ok<AGROW>
            experiments(k).expno = str2double(name); %#ok<AGROW>
        end
    end

    if ~isempty(experiments)
        [~, idx] = sort([experiments.expno]);
        experiments = experiments(idx);
        % Remove duplicates that can arise in recursive search.
        [~, ia] = unique(string({experiments.path}), 'stable');
        experiments = experiments(sort(ia));
    end
end

function row = make_empty_row()
    row = struct( ...
        'AcqDateTime', NaT, ...
        'AcqDateTimeText', "", ...
        'ExpNo', NaN, ...
        'ScanName', "", ...
        'Method', "", ...
        'TR_ms', NaN, ...
        'TE_ms', NaN, ...
        'FlipAngle_deg', NaN, ...
        'NAverages', NaN, ...
        'NRepetitions', NaN, ...
        'FOV_Read_mm', NaN, ...
        'FOV_Phase_mm', NaN, ...
        'FOV_Slice_mm', NaN, ...
        'Matrix_Read', NaN, ...
        'Matrix_Phase', NaN, ...
        'Matrix_Slice', NaN, ...
        'Bandwidth_Hz', NaN, ...
        'RefPower_W', NaN, ...
        'ReceiverGain', NaN, ...
        'TI_ms', NaN, ...
        'MapShimStatus', "", ...
        'IsSpectroscopy', false, ...
        'ExperimentPath', "");
end

function row = populate_row(expPath, expNo, method, acqp)
    row = make_empty_row();
    row.ExpNo = expNo;
    row.ExperimentPath = string(expPath);
    row.ScanName = string(clean_bruker_string(get_field(acqp, 'ACQ_scan_name', '')));
    row.Method = string(clean_bruker_string(get_field(method, 'Method', '')));

    dt = parse_bruker_datetime(get_field(acqp, 'ACQ_time', ''));
    row.AcqDateTime = dt;
    if isnat(dt)
        row.AcqDateTimeText = "---------- --------";
    else
        row.AcqDateTimeText = string(datestr(dt, 'yyyy-mm-dd HH:MM:SS'));
    end

    row.TR_ms = get_numeric_field(method, 'PVM_RepetitionTime', NaN);

    methodName = char(row.Method);
    if strcmp(methodName, '<Bruker:POSITION>')
        row.TE_ms = 0;
    else
        row.TE_ms = get_first_available_numeric(method, {'PVM_EchoTime','EchoTime'}, NaN);
    end

    row.FlipAngle_deg = get_numeric_field(acqp, 'ACQ_flip_angle', NaN);
    row.NAverages = get_numeric_field(method, 'PVM_NAverages', NaN);
    row.NRepetitions = get_numeric_field(method, 'PVM_NRepetitions', 1);

    isSpec = contains(upper(methodName), 'STEAM') || contains(upper(methodName), 'PRESS');
    row.IsSpectroscopy = isSpec;
    if isSpec
        vox = get_numeric_vector(method, 'PVM_VoxArrSize', [NaN NaN NaN]);
        row.FOV_Read_mm = get_index_or_default(vox, 1, NaN);
        row.FOV_Phase_mm = get_index_or_default(vox, 2, NaN);
        row.FOV_Slice_mm = get_index_or_default(vox, 3, NaN);
        row.Matrix_Read = 1;
        row.Matrix_Phase = 1;
        row.Matrix_Slice = 1;
    else
        fov = get_numeric_vector(method, 'PVM_Fov', [NaN NaN NaN]);
        row.FOV_Read_mm = get_index_or_default(fov, 1, NaN);
        row.FOV_Phase_mm = get_index_or_default(fov, 2, NaN);
        row.FOV_Slice_mm = get_numeric_field(method, 'PVM_SliceThick', NaN);

        mat = get_numeric_vector(method, 'PVM_Matrix', [NaN NaN NaN]);
        row.Matrix_Read  = get_index_or_default(mat, 1, NaN);
        row.Matrix_Phase = get_index_or_default(mat, 2, NaN);
        if numel(mat) >= 3 && ~isnan(mat(3))
            row.Matrix_Slice = mat(3);
        else
            row.Matrix_Slice = get_numeric_field(acqp, 'NSLICES', NaN);
        end
    end

    row.Bandwidth_Hz = get_numeric_field(method, 'PVM_DigSw', NaN);
    row.RefPower_W = get_numeric_field(method, 'PVM_RefPowCh1', 0);
    row.ReceiverGain = get_numeric_field(acqp, 'RG', NaN);
    row.TI_ms = get_numeric_field(method, 'PVM_SelIrInvTime', 0);

    mapShim = get_field(method, 'PVM_MapShimStatus', '');
    if ischar(mapShim) || isstring(mapShim)
        row.MapShimStatus = string(clean_bruker_string(mapShim));
    else
        row.MapShimStatus = string(mat2str(mapShim));
    end
end

function val = get_field(S, fieldName, defaultVal)
    if isstruct(S) && isfield(S, fieldName)
        val = S.(fieldName);
    else
        val = defaultVal;
    end
end

function val = get_numeric_field(S, fieldName, defaultVal)
    val = get_field(S, fieldName, defaultVal);
    if ischar(val) || isstring(val)
        tmp = str2double(string(val));
        if ~isnan(tmp)
            val = tmp;
        else
            val = defaultVal;
        end
    end
    if isempty(val)
        val = defaultVal;
    end
    if numel(val) > 1
        val = val(1);
    end
end

function val = get_first_available_numeric(S, fieldNames, defaultVal)
    val = defaultVal;
    for ii = 1:numel(fieldNames)
        if isfield(S, fieldNames{ii})
            val = get_numeric_field(S, fieldNames{ii}, defaultVal);
            return;
        end
    end
end

function vec = get_numeric_vector(S, fieldName, defaultVec)
    val = get_field(S, fieldName, defaultVec);
    if ischar(val) || isstring(val)
        nums = str2num(char(val)); %#ok<ST2NM>
        if isempty(nums)
            vec = defaultVec;
        else
            vec = nums;
        end
    else
        vec = val;
    end
    if isempty(vec)
        vec = defaultVec;
    end
    vec = vec(:).';
end

function v = get_index_or_default(vec, idx, defaultVal)
    if numel(vec) >= idx && ~isempty(vec(idx))
        v = vec(idx);
    else
        v = defaultVal;
    end
end

function txt = clean_bruker_string(val)
    txt = char(string(val));
    txt = strtrim(txt);
    if numel(txt) >= 2
        if (txt(1) == '<' && txt(end) == '>') || (txt(1) == '"' && txt(end) == '"')
            txt = txt(2:end-1);
        end
    end
    txt = strrep(txt, sprintf('\r'), '');
    txt = strrep(txt, sprintf('\n'), ' ');
    txt = regexprep(txt, '\s+', ' ');
end

function dt = parse_bruker_datetime(rawVal)
    dt = NaT;
    txt = clean_bruker_string(rawVal);
    if isempty(txt)
        return;
    end
    txt = strrep(txt, 'T', ' ');
    candidates = { ...
        'yyyy-mm-dd HH:MM:SS', ...
        'yyyy-mm-dd HH:MM:SS.FFF', ...
        'yyyymmdd HHMMSS', ...
        'yyyymmdd HHMMSS.FFF', ...
        'dd-mmm-yyyy HH:MM:SS', ...
        'ddd mmm dd HH:MM:SS yyyy'};
    for i = 1:numel(candidates)
        try
            dt = datetime(txt, 'InputFormat', candidates{i});
            return;
        catch
        end
    end
    % Try a compact Bruker form like 2025-04-07T15:23:00,123+0000
    txt2 = regexprep(txt, ',\d+', '');
    txt2 = regexprep(txt2, '([+-]\d{4})$', '');
    fmts2 = {'yyyy-mm-dd HH:MM:SS','yyyy-mm-dd HH:MM'};
    for i = 1:numel(fmts2)
        try
            dt = datetime(strtrim(txt2), 'InputFormat', fmts2{i});
            return;
        catch
        end
    end
end

function write_text_report(T, filename, studyName)
    fid = fopen(filename, 'w');
    if fid == -1
        error('extract_bruker_scan_details:FileOpenFailed', 'Could not open %s for writing.', filename);
    end
    c = onCleanup(@() fclose(fid));

    degStr = char(176); % Unicode degree symbol
    fprintf(fid, 'Bruker Scan Details Report\n');
    fprintf(fid, 'Study: %s\n', studyName);
    fprintf(fid, 'Generated: %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
    fprintf(fid, 'Note: FOV order is Read x Phase x Slice.\n\n');

    if isempty(T)
        fprintf(fid, '[No scans found]\n');
        return;
    end

    maxLen = max(strlength(T.ScanName));
    if isempty(maxLen) || isnan(maxLen)
        maxLen = 10;
    end
    maxLen = double(max(maxLen, 10));

    for i = 1:height(T)
        fprintf(fid, '%s E%-4d %*s TR/TE:%8.1f/%6.1fms FA:%5.1f%s NA:%4.1f NRep:%4.1f FOV:%sx%sx%smm %4.0fx%4.0fx%4.0f BW:%8.1fHz RefPow:%7.2fW RG:%6.1f TI:%7.1fms %s\n', ...
            char(T.AcqDateTimeText(i)), ...
            T.ExpNo(i), ...
            maxLen, char(T.ScanName(i)), ...
            T.TR_ms(i), T.TE_ms(i), T.FlipAngle_deg(i), degStr, ...
            T.NAverages(i), T.NRepetitions(i), ...
            fmt_num(T.FOV_Read_mm(i)), fmt_num(T.FOV_Phase_mm(i)), fmt_num(T.FOV_Slice_mm(i)), ...
            T.Matrix_Read(i), T.Matrix_Phase(i), T.Matrix_Slice(i), ...
            T.Bandwidth_Hz(i), T.RefPower_W(i), T.ReceiverGain(i), T.TI_ms(i), char(T.MapShimStatus(i)));
    end
end

function write_json_report(T, filename, studyName)
    payload = struct();
    payload.study_name = studyName;
    payload.generated = datestr(now, 'yyyy-mm-dd HH:MM:SS');
    payload.note = 'FOV order is Read x Phase x Slice.';
    payload.scans = table2struct(T);
    txt = jsonencode(payload, 'PrettyPrint', true);
    fid = fopen(filename, 'w');
    if fid == -1
        error('extract_bruker_scan_details:FileOpenFailed', 'Could not open %s for writing.', filename);
    end
    c = onCleanup(@() fclose(fid)); %#ok<NASGU>
    fwrite(fid, txt, 'char');
end

function s = fmt_num(x)
    if isnan(x)
        s = 'NaN';
    elseif abs(x) < 10
        s = sprintf('%.1f', x);
    elseif abs(x - round(x)) < 1e-8
        s = sprintf('%.0f', x);
    else
        s = sprintf('%.1f', x);
    end
end
