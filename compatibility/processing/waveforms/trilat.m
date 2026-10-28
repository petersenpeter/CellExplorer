function b = trilat(X,Y,A,beta0,plots,waveforms_in)
% Trilateration estimation of unit location
%
% Implementation sources:
% https://stackoverflow.com/questions/31670411/find-position-based-on-signal-strength-intersection-area-between-circles
% https://gis.stackexchange.com/questions/40660/trilateration-algorithm-for-n-amount-of-points
% -------
% Input:
% X:        (n,1)-Matrix with x coordinates of n electrode sites
% Y:        (n,1)-Matrix with y coordinates of n electrode sites
% A:        Spike amplitude vector in µV with n elements
% plots:    Display spatial location relative to the electrode sites (boolean and optional)
% waveforms_in: (n,m)-Matrix with average m-length waveforms from n sites (optional)
%
% Output:
% b:        Estimated unit position (in µm)
% -------

% By Peter Petersen
% petersen.peter@gmail.com

% Making sure the dimension of the input is correct
% Compatibility entry point. Implementation: ce.processing.waveforms.fitPosition2d.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = X; end
if nargin >= 2, ceArgs{end+1} = Y; end
if nargin >= 3, ceArgs{end+1} = A; end
if nargin >= 4, ceArgs{end+1} = beta0; end
if nargin >= 5, ceArgs{end+1} = plots; end
if nargin >= 6, ceArgs{end+1} = waveforms_in; end
if nargout == 0
    ce.processing.waveforms.fitPosition2d(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.processing.waveforms.fitPosition2d(ceArgs{:});
    if nargout >= 1, b = ceOutputs{1}; end
end
end
