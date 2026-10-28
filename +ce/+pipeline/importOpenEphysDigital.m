function data = importOpenEphysDigital(session)
% Import and persist using the established MAT filename and variable.
data = ce.io.openephys.readDigital(session);
ce.io.saveStruct(data,'digitalseries','session',session,'dataName','openephysDig');
end
