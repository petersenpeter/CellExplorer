function varargout = FindInInterval(varargin)
% Compatibility entry point for the bundled native implementation.
if nargout==0
    ce.native.FindInInterval(varargin{:});
else
    [varargout{1:nargout}]=ce.native.FindInInterval(varargin{:});
end
end
