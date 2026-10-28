function mono_res = ce_MonoSynConvClick(spikes,varargin)
%  INPUTS
    %
    %  spikes = CellExplorer struct with below required fields:
    %      .times = cell array with timestamps for each unit in seconds
    %      .shankID = numeric vector with a shank id for each cell.
    %      .cluID =  numeric vector with cluster ID for each cell
    %      .spindices Nx2 matrix with spike times and a unique ID for each cell. Spike times must be sorted.
    %       spindices can be generated with the script generateSpinDices.m
    %
    %  OPTIONAL INPUTS:
    %
    %  includeInhibitoryConnections = boolean, whether to detect inhibitory connections
    %
    %  binSize = timebin to compute CCG (in seconds)
    %
    %  duration = window to compute CCG (in seconds)
    %
    %  epoch = [start end] (in seconds)
    %
    %  cells = N x 2 matrix -  [sh celID] to include (NOTE indexing will be
    %          done on full spikeIDlist
    %
    %  conv_w = # of time bins for computing the CI for the CCG.
    %
    %  alpha = type I error for significance testing using convolution
    %     technique. Stark et al, 2009
    %
    %  calls: CCG, ce_InInterval,FindInInterval (from FMA toolbox)
    %         gui_MonoSyn, ce_cch_conv
    %
    %  OUTPUT
    %  mono_res = struct with below fields
    %      .alpha = p-value
    %      .ccgR = 3D CCG (time x ref x target;
    %      .sig_con = list of significant CCG;
    %      .Pred = predicted Poisson rate;
    %      .Bounds = conf. intervals of Poisson rate;
    %      .conv_w = convolution windows (ms)
    %      .completeIndex = cell ID index;
    %      .binSize = binSize;
    %      .duration = duration;
    %      .manualEdit = visual confirmation of connections
    %      .Pcausal = probability of getting more excess in the causal than anticausal direction;
    %      .FalsePositive = FalsePositive rate from English et al., 2017;
    %      .TruePositive = TruePositive rate from English et al., 2017;

    %  EXAMPLE:
    %  mono_res = ce_MonoSynConvClick (spikes,'sr',sr)
    %  mono_res = ce_MonoSynConvClick (spikes,'binsize',.0005,'duration',.2, ...
    %  'alpha',.05,'conv_w',20,'cells',[1 2;1 3;4 5;8 8],'epoch',[10 3000; 4000 5000],'sr',sr);
    %

    % Script by Peter Petersen
    % Adapted by algorithms and previous versions developed by Sam McKenzie, Eran Stark, and others.
    % 24-06-2020
% Compatibility entry point. Implementation: ce.metrics.monosynaptic.detectConnections.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = spikes; end
ceArgs = [ceArgs, varargin];
if nargout == 0
    ce.metrics.monosynaptic.detectConnections(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.metrics.monosynaptic.detectConnections(ceArgs{:});
    if nargout >= 1, mono_res = ceOutputs{1}; end
end
end
