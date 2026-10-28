function varargout = CCGHeart(varargin)
% Compatibility entry point for the bundled native implementation.
if nargout==0
    ce.native.CCGHeart(varargin{:});
else
    [varargout{1:nargout}]=ce.native.CCGHeart(varargin{:});
end
end
