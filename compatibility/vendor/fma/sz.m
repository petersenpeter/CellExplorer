function sz(varargin)

% Compatibility entry point. Implementation: ce.vendor.fma.sz.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
ceArgs = [ceArgs, varargin];
ce.vendor.fma.sz(ceArgs{:});
end
