    IF COL_LENGTH('RDS.FactSchoolPerformanceIndicators', 'SchoolYearId') IS NULL
    BEGIN
        ALTER TABLE RDS.FactSchoolPerformanceIndicators ADD SchoolYearId INT NULL;
    END
	
