function params = read_bruker_param_file(filepath, debugMsgs)
%READ_BRUKER_PARAM_FILE Read a Bruker parameter file into a MATLAB struct.
%
% params = READ_BRUKER_PARAM_FILE(filepath)
% params = READ_BRUKER_PARAM_FILE(filepath, debugMsgs)
%
% Supported forms:
%   ##$Param=value
%   ##$Param=( n )
%   <multiline values>
%   ##$String=<text>
%
% Behaviour
% ---------
% - Numeric vectors/matrices are converted to numeric arrays when possible.
% - Multi-line array payloads are reshaped using the declared parameter size.
% - Strings and mixed content are preserved as text.
% - Parameter names are normalised into valid struct field names when needed.
%
% This function aims to be safer and more reusable than an eval-heavy script.

    if nargin < 2
        debugMsgs = false;
    end

    filepath = char(filepath);
    if ~isfile(filepath)
        error('read_bruker_param_file:FileNotFound', '%s does not exist.', filepath);
    end

    if debugMsgs
        fprintf('Reading parameters from %s\n', filepath);
    end

    fid = fopen(filepath, 'r');
    if fid == -1
        error('read_bruker_param_file:FileOpenFailed', 'Could not open %s', filepath);
    end
    cleanupObj = onCleanup(@() fclose(fid)); %#ok<NASGU>

    params = struct();
    readingArray = false;
    paramName = '';
    paramSize = [];
    buffer = {};

    while true
        tline = fgetl(fid);
        if ~ischar(tline)
            if readingArray
                params.(paramName) = finalise_array(buffer, paramSize);
            end
            break;
        end

        if readingArray
            if starts_new_parameter(tline)
                params.(paramName) = finalise_array(buffer, paramSize);
                readingArray = false;
                paramName = '';
                paramSize = [];
                buffer = {};
                % fall through to parse the current line as a new parameter
            else
                buffer{end+1} = tline; %#ok<AGROW>
                continue;
            end
        end

        tok = regexp(tline, '^##\$(.+)=\(\s*(.+?)\s*\)$', 'tokens', 'once');
        if ~isempty(tok)
            paramName = sanitise_field_name(tok{1});
            paramSize = parse_declared_size(tok{2});
            readingArray = true;
            buffer = {};
            continue;
        end

        tok = regexp(tline, '^##\$(.+?)=(.*)$', 'tokens', 'once');
        if ~isempty(tok)
            key = sanitise_field_name(tok{1});
            raw = strtrim(tok{2});
            params.(key) = parse_inline_value(raw);
        end
    end
end

function tf = starts_new_parameter(tline)
    tf = startsWith(tline, '##$');
end

function out = parse_inline_value(raw)
    raw = strtrim(raw);
    if isempty(raw)
        out = '';
        return;
    end

    % Keep bracketed / angle bracket strings intact.
    if startsWith(raw, '<') && endsWith(raw, '>')
        out = raw;
        return;
    end
    if startsWith(raw, '"') && endsWith(raw, '"')
        out = raw;
        return;
    end

    nums = str2num(raw); %#ok<ST2NM>
    if ~isempty(nums)
        out = nums;
    else
        out = raw;
    end
end

function sz = parse_declared_size(txt)
    parts = regexp(txt, '[,\s]+', 'split');
    parts = parts(~cellfun('isempty', parts));
    sz = zeros(1, numel(parts));
    for i = 1:numel(parts)
        sz(i) = str2double(parts{i});
    end
    sz = sz(~isnan(sz));
    if isempty(sz)
        sz = [1 1];
    elseif isscalar(sz)
        sz = [sz 1];
    end
end

function out = finalise_array(lines, declaredSize)
    raw = strtrim(strjoin(lines, newline));
    nums = str2num(raw); %#ok<ST2NM>

    if ~isempty(nums)
        out = nums;
        if ~isempty(declaredSize) && numel(out) == prod(declaredSize)
            try
                reshaped = reshape(out, declaredSize);
                if numel(declaredSize) >= 2
                    permOrder = 1:numel(declaredSize);
                    permOrder(1:2) = [2 1];
                    reshaped = permute(reshaped, permOrder);
                end
                out = reshaped;
            catch
                % Fall back to flat numeric vector.
            end
        end
    else
        out = raw;
    end
end

function name = sanitise_field_name(name)
    name = matlab.lang.makeValidName(strtrim(name));
end
