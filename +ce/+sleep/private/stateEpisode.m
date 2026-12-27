function STATEints = stateEpisode(STATEints,maxintdur,minSTATEdur)
%STATEEPISODE Join the intervals of one state into episodes.
%
%INPUTS
%   STATEints   [n x 2] start and end times of the state
%   maxintdur   longest interruption that is bridged
%   minSTATEdur shortest episode that is kept
%
% From Buzcode (IDStateEpisode). DLevenstein.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

STATEints = mergeSeparatedInts(STATEints,maxintdur);
STATElengths = STATEints(:,2)-STATEints(:,1);
STATEints = STATEints(STATElengths>=minSTATEdur,:);

end
