CREATE PROCEDURE [Utilities].[Get_StagingColumnPopulation]
	@FactTypeCode varchar(50)
AS
BEGIN
	SET NOCOUNT ON;

	SET @FactTypeCode = NULLIF(LTRIM(RTRIM(@FactTypeCode)), '');

	IF @FactTypeCode IS NULL
		THROW 50000, 'FactTypeCode is required.', 1;

	IF NOT EXISTS (SELECT 1 FROM rds.DimFactTypes WHERE FactTypeCode = @FactTypeCode)
		THROW 50001, 'FactTypeCode was not found in rds.DimFactTypes.', 1;

	SELECT DISTINCT
		reports.ReportCode,
		LTRIM(RTRIM(metadata.Destination_Staging_Table_Name)) AS StagingTable,
		LTRIM(RTRIM(metadata.Destination_Staging_Column_Name)) AS StagingColumn
	INTO #RequiredColumns
	FROM app.GenerateReport_FactType AS reportFactType
	INNER JOIN rds.DimFactTypes AS factType
		ON factType.DimFactTypeId = reportFactType.FactTypeId
	INNER JOIN app.GenerateReports AS reports
		ON reports.GenerateReportId = reportFactType.GenerateReportId
	INNER JOIN app.EtlMetadata AS metadata
		ON metadata.EDFacts_File_Spec_Number = reports.ReportCode
	WHERE factType.FactTypeCode = @FactTypeCode
		AND NULLIF(LTRIM(RTRIM(metadata.Destination_Staging_Table_Name)), '') IS NOT NULL
		AND NULLIF(LTRIM(RTRIM(metadata.Destination_Staging_Column_Name)), '') IS NOT NULL
		AND metadata.Destination_Staging_Table_Name NOT LIKE 'N/A%'
		AND metadata.Destination_Staging_Column_Name NOT LIKE 'N/A%';

	DECLARE @ErrorMessage nvarchar(2048);

	SELECT TOP (1) @ErrorMessage = N'ETL metadata references a missing staging table or column: '
		+ LEFT(required.StagingTable, 500) + N'.' + LEFT(required.StagingColumn, 500)
	FROM #RequiredColumns AS required
	LEFT JOIN sys.schemas AS schemas
		ON schemas.name = N'Staging'
	LEFT JOIN sys.tables AS tables
		ON tables.schema_id = schemas.schema_id
		AND tables.name = required.StagingTable COLLATE DATABASE_DEFAULT
	LEFT JOIN sys.columns AS columns
		ON columns.object_id = tables.object_id
		AND columns.name = required.StagingColumn COLLATE DATABASE_DEFAULT
	WHERE columns.column_id IS NULL;

	IF @ErrorMessage IS NOT NULL
		THROW 50002, @ErrorMessage, 1;

	CREATE TABLE #ColumnPopulation
	(
		StagingTable sysname COLLATE DATABASE_DEFAULT NOT NULL,
		StagingColumn sysname COLLATE DATABASE_DEFAULT NOT NULL,
		PercentagePopulated decimal(5, 2) NULL
	);

	DECLARE @StagingTable sysname;
	DECLARE @ColumnCounts nvarchar(max);
	DECLARE @ColumnValues nvarchar(max);
	DECLARE @Sql nvarchar(max);

	DECLARE stagingTables CURSOR LOCAL FAST_FORWARD FOR
		SELECT DISTINCT CONVERT(sysname, StagingTable)
		FROM #RequiredColumns;

	OPEN stagingTables;
	FETCH NEXT FROM stagingTables INTO @StagingTable;

	WHILE @@FETCH_STATUS = 0
	BEGIN
		SELECT
			@ColumnCounts = STRING_AGG(CONVERT(nvarchar(max),
				N'COUNT_BIG(CASE WHEN ' + QUOTENAME(columns.name) + N' IS NOT NULL'
				+ CASE WHEN columns.system_type_id IN (35, 99, 167, 175, 231, 239)
					THEN N' AND NULLIF(LTRIM(RTRIM(CONVERT(nvarchar(max), '
						+ QUOTENAME(columns.name) + N'))), N'''') IS NOT NULL'
					ELSE N'' END
				+ N' THEN 1 END) AS ' + QUOTENAME(columns.name)), N', '),
			@ColumnValues = STRING_AGG(CONVERT(nvarchar(max),
				N'(N''' + REPLACE(columns.name, N'''', N'''''') + N''', totals.'
				+ QUOTENAME(columns.name) + N')'), N', ')
		FROM sys.columns AS columns
		WHERE columns.object_id = OBJECT_ID(N'[Staging].' + QUOTENAME(@StagingTable), N'U')
			AND EXISTS
			(
				SELECT 1
				FROM #RequiredColumns AS required
				WHERE required.StagingTable = @StagingTable
					AND required.StagingColumn = columns.name COLLATE DATABASE_DEFAULT
			);

		SET @Sql = N'
			INSERT INTO #ColumnPopulation (StagingTable, StagingColumn, PercentagePopulated)
			SELECT @TableName, population.StagingColumn,
				CONVERT(decimal(5, 2), 100.0 * population.PopulatedCount
					/ NULLIF(totals.[__TotalRowCount], 0))
			FROM
			(
				SELECT COUNT_BIG(*) AS [__TotalRowCount], ' + @ColumnCounts + N'
				FROM [Staging].' + QUOTENAME(@StagingTable) + N'
			) AS totals
			CROSS APPLY (VALUES ' + @ColumnValues + N')
				AS population (StagingColumn, PopulatedCount);';

		EXEC sys.sp_executesql @Sql, N'@TableName sysname', @TableName = @StagingTable;

		FETCH NEXT FROM stagingTables INTO @StagingTable;
	END;

	CLOSE stagingTables;
	DEALLOCATE stagingTables;

	SELECT
		STRING_AGG(CONVERT(nvarchar(max), required.ReportCode), N', ')
			WITHIN GROUP (ORDER BY required.ReportCode) AS EdFactsReportCode,
		N'Staging.' + population.StagingTable AS StagingTable,
		population.StagingColumn,
		population.PercentagePopulated
	FROM #ColumnPopulation AS population
	INNER JOIN #RequiredColumns AS required
		ON required.StagingTable = population.StagingTable
		AND required.StagingColumn = population.StagingColumn
	GROUP BY population.StagingTable, population.StagingColumn, population.PercentagePopulated
	ORDER BY population.StagingTable, population.StagingColumn;
END;
GO