% LEGACY_SCRIPT_WRAPPER
% Example wrapper showing how a previously hard-coded workflow maps to the
% packaged function interface.

raw_data_path = '/Users/u1982583/Desktop/testdata';
working_path  = '/Users/u1982583/Desktop/testdata/Oct_15-04-2025/PETALUTE_recons';
study_path    = '20250407-400 2';

filepath_in  = fullfile(raw_data_path, study_path);
filepath_out = fullfile(working_path, study_path);

if ~exist(filepath_out, 'dir')
    mkdir(filepath_out);
end

T = extract_bruker_scan_details(filepath_in, ...
    'OutputDir', filepath_out, ...
    'StudyName', study_path, ...
    'WriteText', true, ...
    'WriteCSV', true, ...
    'WriteJSON', true);

disp(T)
