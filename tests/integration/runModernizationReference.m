function result=runModernizationReference(source,destination)
%RUNMODERNIZATIONREFERENCE Reproducible read-only source / temporary-write checks.
assert(~startsWith([ce.io.canonicalPath(destination),filesep],[ce.io.canonicalPath(source),filesep]));
result=struct('matlab',version,'computer',computer,'core',[],'theta',[],'acg',[]);
result.core=runTutorialCoreSmoke(source);
result.theta=runTutorialThetaSmoke(source);
result.acg=runTutorialAcgSmoke(source);
result.scope='Tutorial spikes/metrics copied to temporary sessions; theta uses synthetic LFP. No full-recording raw waveform recomputation.';
if ~isfolder(destination), mkdir(destination); end
ce.io.writeJson(fullfile(destination,'reference-validation.json'),result);
end
