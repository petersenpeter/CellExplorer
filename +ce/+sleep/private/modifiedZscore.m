function normdata = modifiedZscore(data)
%MODIFIEDZSCORE Median-based z-score of each column, robust to outliers.
%
%   normdata = modifiedZscore(data)     data is [Nt x Ndim]
%
% Each column has its median subtracted and is divided by its mean absolute
% deviation, times 0.6745. NaN values are ignored in both.
%
% From Buzcode (NormToInt with the 'modZ' option, which is the only one the
% sleep scoring uses). DLevenstein, Summer 2016.
%
% Licence: GNU General Public License v3, as Buzcode (see +ce/+sleep/LICENSE).

intmedian = nanmedian(data);
intMAD = mad(data,[],1);
intmedianlong = repmat(intmedian,length(data(:,1)),1);
intMADlong = repmat(intMAD,length(data(:,1)),1);
normdata = 0.6745*(data-intmedianlong)./intMADlong;

end
