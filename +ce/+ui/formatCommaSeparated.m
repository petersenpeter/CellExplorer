function s1 = formatCommaSeparated(n)
    s1 = regexprep(num2str(n),'\s+',', ');
