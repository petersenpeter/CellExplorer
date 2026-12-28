function iso = isoFromWallClock(text,timeZone)
%ISOFROMWALLCLOCK Wall-clock text in timeZone as ISO 8601 with its UTC offset.
moment = datetime(text,'InputFormat','yyyy-MM-dd HH:mm:ss','TimeZone',timeZone);
moment.Format = 'yyyy-MM-dd''T''HH:mm:ssXXX';
iso = char(moment);
end
