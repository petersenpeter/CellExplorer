function records = listRecords(api,model,filter)
%LISTRECORDS Every record of a model matching exact-value filters, all pages.
records = recordList(api.load(model,'filter',filter,'load_all',true),model);
end
