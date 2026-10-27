function candidate=importEpochFileTimes(session,inside)
%IMPORTEPOCHFILETIMES Derive contiguous intervals from complete typed frames.
candidate=session; base=session.general.basePath;
if ~inside, base=fileparts(base); end
sr=session.extracellular.sr; channels=session.extracellular.nChannels;
assert(isnumeric(sr) && isscalar(sr) && isfinite(sr) && sr>0 && ...
    isnumeric(channels) && isscalar(channels) && isfinite(channels) && channels>0 && channels==fix(channels), ...
    'ce:io:InvalidEpochMetadata','Define a valid sampling rate and channel count before importing epoch times.');
bytes=ce.io.binaryPrecision(session.extracellular.precision); start=0;
for k=1:numel(session.epochs)
    name=session.epochs{k}.name; folder=fullfile(base,name);
    file=fullfile(folder,[name,'.dat']);
    if ~isfile(file), file=fullfile(folder,'amplifier.dat'); end
    if ~isfile(file), error('ce:io:MissingEpochFile','No recording file found for epoch %d (%s).',k,name); end
    info=dir(file); frames=info.bytes/(channels*bytes);
    if frames~=fix(frames) || frames==0
        error('ce:io:InvalidEpochFile','Epoch %d must contain a nonempty, whole number of channel frames.',k);
    end
    candidate.epochs{k}.startTime=start;
    candidate.epochs{k}.stopTime=start+frames/sr;
    start=candidate.epochs{k}.stopTime;
end
end
