    IF COL_LENGTH('Staging.SchoolPerformanceIndicators', 'LeaIdentifierSea') IS NULL
    BEGIN
        ALTER TABLE Staging.SchoolPerformanceIndicators ADD LeaIdentifierSea nvarchar(50) NOT NULL;
    END
	
