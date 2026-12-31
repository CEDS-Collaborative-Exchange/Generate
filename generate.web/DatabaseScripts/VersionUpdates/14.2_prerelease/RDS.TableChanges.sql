--CIID-5858
--Remove the IDEA Educational Environment columns from the Discipline report table.
--They are not part of the EDFacts reporting requirements for Discipline, and no Discipline report uses them.
--(guarded so the script can be re-run against a database that no longer has the columns)
IF COL_LENGTH(N'[RDS].[ReportEDFactsK12StudentDisciplines]', N'IDEAEDUCATIONALENVIRONMENTFOREARLYCHILDHOOD') IS NOT NULL
BEGIN
	ALTER TABLE RDS.ReportEDFactsK12StudentDisciplines DROP COLUMN IDEAEDUCATIONALENVIRONMENTFOREARLYCHILDHOOD;
END;

IF COL_LENGTH(N'[RDS].[ReportEDFactsK12StudentDisciplines]', N'IDEAEDUCATIONALENVIRONMENTFORSCHOOLAGE') IS NOT NULL
BEGIN
	ALTER TABLE RDS.ReportEDFactsK12StudentDisciplines DROP COLUMN IDEAEDUCATIONALENVIRONMENTFORSCHOOLAGE;
END;
