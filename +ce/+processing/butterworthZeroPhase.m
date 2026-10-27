function filtered=butterworthZeroPhase(samples,order,cutoff,type)
%BUTTERWORTHZEROPHASE Butterworth filtfilt using stable second-order sections.
% Cutoff is normalized to Nyquist, as in butter. Retains the filter design
% while avoiding ill-conditioned direct-form coefficients for narrow bands.
% MATLAB applies endpoint initialization per section: finite-window edge
% transients can differ from direct-form filtfilt despite the same response.
[z,p,k]=butter(order,cutoff,type);
[sos,g]=zp2sos(z,p,k);
filtered=filtfilt(sos,g,samples);
end
