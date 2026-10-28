function session = preprocessOpenEphysData(varargin)
% https://open-ephys.github.io/gui-docs/User-Manual/Recording-data/Binary-format.html

    % Processing steps:
    % 1. Detects epochs (name and duration from experiments and recording folders)
    % 2. Imports extracellular metadata and Channel coordinates from the first structure.oebin file
    % 3. Epoch durations
    % 4. Saving session struct
    % 5. Merge dat/bin files to single binary .dat file in basepath
    % 6. Merge lfp files
    % 7. Merge digital timeseries
    %
    % Notes for repeated runs:
    % - Steps 2-4 re-import the extracellular metadata from structure.oebin and save the session
    %   struct. Pass 'saveMat',false (and re-apply your reviewed fields) to avoid overwriting a
    %   session struct you have edited, e.g. in gui_session.
    % - An existing basename.dat/.lfp of the expected size is kept. One of a different size is
    %   re-concatenated (overwritten) by default; pass 'overwrite',false to stop with an error instead.
% Compatibility entry point. Implementation: ce.pipeline.preprocessOpenEphys.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.pipeline.preprocessOpenEphys(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.pipeline.preprocessOpenEphys(ceArgs{:});
    if nargout >= 1, session = ceOutputs{1}; end
end
end
