function [here,there] = reviewWaiting(items)
%REVIEWWAITING Fields of a plan that are left to a reviewed synchronization.
% Read from the items' actions as they are when the plan is carried out.
%   here    labels of what differs in the session and is not sent
%   there   labels of what differs in BrainSTEM and is not taken. What the session
%           file owns does not count: it is sent, never taken.
% An item that is sent, taken or merged is settled, whichever side had changed.
unsettled = ~ismember({items.action},{'push','pull','merge'}); states = {items.state};
unsent = unsettled & ismember(states,{'conflict','localChanged','localOnly'});
untaken = unsettled & ismember(states,{'conflict','remoteChanged','remoteOnly'}) & ~strcmp({items.owner},'local');
here = unique({items(unsent).label},'stable'); there = unique({items(untaken).label},'stable');
end
