function showSessionValidation(session)
%SHOWSESSIONVALIDATION Present the machine-readable session validation report.
report = ce.data.validateSession(session);
ce.ui.showValidationReport(report);
end
