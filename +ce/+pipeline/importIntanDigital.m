function data = importIntanDigital(session)
% Import and persist using the established MAT filename and variable.
data = ce.io.intan.readDigital(session);
disp('Saving digital channels')
ce.io.saveStruct(data,'digitalseries','session',session,'dataName','intanDig');
end
