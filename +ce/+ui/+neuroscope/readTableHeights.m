function heights=readTableHeights(file)
%READTABLEHEIGHTS Read validated personal UI sizes, never session metadata.
layout=ce.ui.neuroscope.readLayoutPreferences(file);
heights=layout.tableHeights;
end
