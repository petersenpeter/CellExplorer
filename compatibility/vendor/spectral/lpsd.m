function [Pxx, f, C] = lpsd(x, windowfcn, fmin, fmax, Jdes, Kdes, Kmin, fs, xi)
%LPSD Power spectrum estimation with a logarithmic frequency axis
%   [Pxx, f, C] = LPSD(x, windowfcn, fmin, fmax, Jdes, Kdes, Kmin, fs, xi)
%   estimates the power spectrum or power spectral density of the time
%   series x at JDES frequencies equally spaced (on a logarithmic scale)
%   from FMIN to FMAX.
%
%   The parameters are:
%
%     x:          time series to be transformed
%     windowfcn:  function handle to windowing function (i.e. @hanning)
%     fmin:       lowest frequency to estimate
%     fmax:       highest frequency to estimate
%     Jdes:       desired number of Fourier frequencies
%     Kdes:       desired number of averages
%     Kmin:       minimum number of averages
%     fs:         sampling rate
%     xi:         fractional overlap between segments (0 <= xi < 1)
%
%   The outputs are:
%
%     Pxx:        vector of (uncalibrated) power spectrum estimates
%     f:          vector of frequencies corresponding to Pxx
%     C:          structure containing calibration factors to calibrate Pxx
%                 into either power spectral density or power spectrum.
%
%   The implementation follows references [1] and [2] quite closely; in
%   particular, the variable names used in the program generally correspond
%   to the variables in the paper; and the corresponding equation numbers
%   are indicated in the comments.
%
%   References:
%     [1] Michael Tröbs and Gerhard Heinzel, "Improved spectrum estimation
%     from digitized time series on a logarithmic frequency axis," in
%     Measurement, vol 39 (2006), pp 120-129.
%       * http://dx.doi.org/10.1016/j.measurement.2005.10.010
%       * http://pubman.mpdl.mpg.de/pubman/item/escidoc:150688:1
%
%     [2] Michael Tröbs and Gerhard Heinzel, Corrigendum to "Improved
%     spectrum estimation from digitized time series on a logarithmic
%     frequency axis."
%
%   Author(s): Tobin Fricke <tobin.fricke@ligo.org> 2012-04-17

% Sanity check the input arguments
% Compatibility entry point. Implementation: ce.vendor.spectral.lpsd.
% Public argument/output counts and omitted optional arguments are preserved.
ceArgs = {};
if nargin >= 1, ceArgs{end+1} = x; end
if nargin >= 2, ceArgs{end+1} = windowfcn; end
if nargin >= 3, ceArgs{end+1} = fmin; end
if nargin >= 4, ceArgs{end+1} = fmax; end
if nargin >= 5, ceArgs{end+1} = Jdes; end
if nargin >= 6, ceArgs{end+1} = Kdes; end
if nargin >= 7, ceArgs{end+1} = Kmin; end
if nargin >= 8, ceArgs{end+1} = fs; end
if nargin >= 9, ceArgs{end+1} = xi; end
if nargout == 0
    ce.vendor.spectral.lpsd(ceArgs{:});
else
    ceOutputs = cell(1,nargout);
    [ceOutputs{:}] = ce.vendor.spectral.lpsd(ceArgs{:});
    if nargout >= 1, Pxx = ceOutputs{1}; end
    if nargout >= 2, f = ceOutputs{2}; end
    if nargout >= 3, C = ceOutputs{3}; end
end
end
