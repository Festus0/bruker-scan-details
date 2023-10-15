function tests = test_read_bruker_param_file_smoke
% Basic smoke test placeholder for MATLAB's unit testing framework.
% Usage:
%   results = runtests('tests')

    tests = functiontests(localfunctions);
end

function testParserReadsInlineAndArrayParameters(testCase)
    tmp = tempname;
    fid = fopen(tmp, 'w');
    fprintf(fid, '##$Foo=123\n');
    fprintf(fid, '##$Bar=<hello>\n');
    fprintf(fid, '##$Baz=( 2, 2 )\n1 2 3 4\n');
    fclose(fid);

    p = read_bruker_param_file(tmp);
    verifyEqual(testCase, p.Foo, 123);
    verifyEqual(testCase, p.Bar, '<hello>');
    verifyTrue(testCase, isnumeric(p.Baz));
    delete(tmp);
end
