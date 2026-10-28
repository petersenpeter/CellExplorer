function minmax(varargin)

% Compatibility entry point. Implementation: ce.vendor.fma.minmax.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
ce.vendor.fma.minmax(ceArgs{:});
end
