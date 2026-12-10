/***********************************************************************
April 11, 2023
End to End Test for FS052
************************************************************************/

ALTER PROCEDURE [app].[FS052_TestCase] 
	@SchoolYear INT
AS
BEGIN
		--Create SY Start / SY End variables
		declare @SYStart varchar(10) = CAST('07/01/' + CAST(@SchoolYear - 1 AS VARCHAR(4)) AS DATE)
		declare @SYEnd varchar(10) = CAST('06/30/' + CAST(@SchoolYear AS VARCHAR(4)) AS DATE)

	--clear the tables for the next run
	IF OBJECT_ID('tempdb..#C052Staging') IS NOT NULL
	DROP TABLE #C052Staging

	IF OBJECT_ID('tempdb..#TempRacesUpdate') IS NOT NULL
	DROP TABLE #TempRacesUpdate

	IF OBJECT_ID('tempdb..#SEA_CSA') IS NOT NULL
	DROP TABLE #SEA_CSA
	IF OBJECT_ID('tempdb..#SEA_ST1') IS NOT NULL
	DROP TABLE #SEA_ST1
	IF OBJECT_ID('tempdb..#SEA_ST2') IS NOT NULL
	DROP TABLE #SEA_ST2
	IF OBJECT_ID('tempdb..#SEA_ST3') IS NOT NULL
	DROP TABLE #SEA_ST3
	IF OBJECT_ID('tempdb..#SEA_ST4') IS NOT NULL
	DROP TABLE #SEA_ST4
	IF OBJECT_ID('tempdb..#SEA_TOT') IS NOT NULL
	DROP TABLE #SEA_TOT


	IF OBJECT_ID('tempdb..#LEA_CSA') IS NOT NULL
	DROP TABLE #LEA_CSA
	IF OBJECT_ID('tempdb..#LEA_ST1') IS NOT NULL
	DROP TABLE #LEA_ST1
	IF OBJECT_ID('tempdb..#LEA_ST2') IS NOT NULL
	DROP TABLE #LEA_ST2
	IF OBJECT_ID('tempdb..#LEA_ST3') IS NOT NULL
	DROP TABLE #LEA_ST3
	IF OBJECT_ID('tempdb..#LEA_ST4') IS NOT NULL
	DROP TABLE #LEA_ST4
	IF OBJECT_ID('tempdb..#LEA_TOT') IS NOT NULL
	DROP TABLE #LEA_TOT


	IF OBJECT_ID('tempdb..#SCH_CSA') IS NOT NULL
	DROP TABLE #SCH_CSA
	IF OBJECT_ID('tempdb..#SCH_ST1') IS NOT NULL
	DROP TABLE #SCH_ST1
	IF OBJECT_ID('tempdb..#SCH_ST2') IS NOT NULL
	DROP TABLE #SCH_ST2
	IF OBJECT_ID('tempdb..#SCH_ST3') IS NOT NULL
	DROP TABLE #SCH_ST3
	IF OBJECT_ID('tempdb..#SCH_ST4') IS NOT NULL
	DROP TABLE #SCH_ST4
	IF OBJECT_ID('tempdb..#SCH_TOT') IS NOT NULL
	DROP TABLE #SCH_TOT

	-- Define the test
	DECLARE @SqlUnitTestId INT = 0, @expectedResult INT, @actualResult INT

	IF NOT EXISTS (SELECT 1 FROM App.SqlUnitTest WHERE UnitTestName = 'FS052_UnitTestCase') 
	BEGIN
		SET @expectedResult = 1
		INSERT INTO App.SqlUnitTest (
			UnitTestName,
			StoredProcedureName,
			TestScope,
			IsActive
		) VALUES (
			'FS052_UnitTestCase',
			'FS052_TestCase',
			'FS052',
			1
		)
		SET @SqlUnitTestId = @@IDENTITY
	END 
	ELSE 
	BEGIN
		SELECT 
			@SqlUnitTestId = SqlUnitTestId
		FROM App.SqlUnitTest 
		WHERE UnitTestName = 'FS052_UnitTestCase'
	END
	
	-- Clear out last run
	DELETE FROM App.SqlUnitTestCaseResult WHERE SqlUnitTestId = @SqlUnitTestId

	-- Create test data if needed & doesn't exist (should be rerunnable, but don't insert duplicate records)
	-- Get Custom Membership Date
	DECLARE @cutOffMonth INT, @cutOffDay INT, @customFactTypeDate VARCHAR(10), @MemberDate date
	set @cutOffMonth = 11
	set @cutOffDay = 1

	select @customFactTypeDate = r.ResponseValue
	from app.ToggleResponses r
	INNER join app.ToggleQuestions q 
		on r.ToggleQuestionId = q.ToggleQuestionId
	where q.EmapsQuestionAbbrv = 'MEMBERDTE'

	select @cutOffMonth = SUBSTRING(@customFactTypeDate, 0, CHARINDEX('/', @customFactTypeDate))
	select @cutOffDay = SUBSTRING(@customFactTypeDate, CHARINDEX('/', @customFactTypeDate) + 1, 2)
	select @MemberDate = convert(varchar, @CutoffMonth) + '/' + convert(varchar, @CutoffDay) + '/' + convert(varchar, @SchoolYear-1)

	--Check if Grade 13, Ungraded, and/or Adult Education should be included based on Toggle responses
	declare @toggleGrade13 as bit
 	declare @toggleUngraded as bit
	declare @toggleAdultEd as bit

	select @toggleGrade13 = ISNULL( case when r.ResponseValue = 'true' then 1 else 0 end, 0 ) 
	from app.ToggleQuestions q 
	left outer join app.ToggleResponses r on r.ToggleQuestionId = q.ToggleQuestionId
	where q.EmapsQuestionAbbrv = 'CCDGRADE13'

	select @toggleUngraded = ISNULL( case when r.ResponseValue = 'true' then 1 else 0 end, 0 ) 
	from app.ToggleQuestions q 
	left outer join app.ToggleResponses r on r.ToggleQuestionId = q.ToggleQuestionId
	where q.EmapsQuestionAbbrv = 'CCDUNGRADED'

	select @toggleAdultEd = ISNULL( case when r.ResponseValue = 'true' then 1 else 0 end, 0 )  
	from app.ToggleQuestions q 
	left outer join app.ToggleResponses r on r.ToggleQuestionId = q.ToggleQuestionId
	where q.EmapsQuestionAbbrv = 'ADULTEDU'

	--temp table to hold valid grades to be included 
	DECLARE @GradesList TABLE (GradeLevel varchar(3)) 
	INSERT INTO @GradesList VALUES ('PK'),('KG'),('01'),('02'),('03'),('04'),('05'),('06'),('07'),('08'),('09'),('10'),('11'),('12')

	--Add the 3 additional grade levels if they should be included
	IF @toggleGrade13 = 1
	INSERT INTO @GradesList VALUES ('13')

	IF @toggleUngraded = 1
	INSERT INTO @GradesList VALUES ('UG')

	IF @toggleAdultEd = 1
	INSERT INTO @GradesList VALUES ('ABE')

	IF OBJECT_ID('tempdb..#excludedLeas') IS NOT NULL
	DROP TABLE #excludedLeas

	CREATE TABLE #excludedLeas (
		LeaIdentifierSeaAccountability		VARCHAR(20)
	)

	INSERT INTO #excludedLeas 
	SELECT DISTINCT LEAIdentifierSea
	FROM Staging.K12Organization sko
	LEFT JOIN Staging.OrganizationPhone sop
			ON sko.LEAIdentifierSea = sop.OrganizationIdentifier
			AND sop.OrganizationType in (	SELECT InputCode
										FROM Staging.SourceSystemReferenceData 
										WHERE TableName = 'RefOrganizationType' 
											AND TableFilter = '001156'
											AND OutputCode = 'LEA' AND SchoolYear = @SchoolYear)
	WHERE LEA_IsReportedFederally = 0
		OR LEA_OperationalStatus in ('Closed', 'FutureAgency', 'Inactive', 'Closed_1', 'FutureAgency_1', 'Inactive_1', 'MISSING')
		OR sop.OrganizationIdentifier IS NULL


	--Get the data needed for the tests
	SELECT  
		ske.StudentIdentifierState,
		ske.LEAIdentifierSeaAccountability,
		ske.SchoolIdentifierSea,
		-- Use the EDFacts grade code (e.g. '01'), not the raw Staging code (e.g. '01_1'),
		-- so the GradeLevel test cases can match RDS.ReportEDFactsK12StudentCounts.GRADELEVEL
		rgls.GradeLevelCode AS GradeLevel,
		CASE
			WHEN ske.HispanicLatinoEthnicity = 1 THEN 'HI7' 
			WHEN spr.RaceType = 'AmericanIndianorAlaskaNative' THEN 'AM7'
			WHEN spr.RaceType = 'Asian' THEN 'AS7'
			WHEN spr.RaceType = 'BlackorAfricanAmerican' THEN 'BL7'
			WHEN spr.RaceType = 'NativeHawaiianorOtherPacificIslander' THEN 'PI7'
			WHEN spr.RaceType = 'White' THEN 'WH7'
			WHEN spr.RaceType = 'TwoorMoreRaces' THEN 'MU7'
			WHEN spr.RaceType = 'AmericanIndianorAlaskaNative_1' THEN 'AM7'
			WHEN spr.RaceType = 'Asian_1' THEN 'AS7'
			WHEN spr.RaceType = 'BlackorAfricanAmerican_1' THEN 'BL7'
			WHEN spr.RaceType = 'NativeHawaiianorOtherPacificIslander_1' THEN 'PI7'
			WHEN spr.RaceType = 'White_1' THEN 'WH7'
			WHEN spr.RaceType = 'TwoorMoreRaces_1' THEN 'MU7'
			WHEN spr.RaceType = 'DemographicRaceTwoOrMoreRaces' THEN 'MU7'
			WHEN spr.RaceType = 'DemographicRaceTwoOrMoreRaces_1' THEN 'MU7'
		END AS RaceEdFactsCode,
		CASE ske.Sex
				WHEN 'Male' THEN 'M'
				WHEN 'Female' THEN 'F'
				WHEN 'Male_1' THEN 'M'
				WHEN 'Female_1' THEN 'F'
				ELSE 'MISSING'
		END AS SexEdFactsCode

	INTO #c052Staging
	FROM Staging.K12Enrollment ske
		LEFT JOIN RDS.vwDimGradeLevels rgls
			ON rgls.SchoolYear = ske.SchoolYear
			AND ske.GradeLevel = rgls.GradeLevelMap
			AND rgls.GradeLevelTypeDescription = 'Entry Grade Level'

		LEFT JOIN Staging.K12PersonRace spr
			ON ske.SchoolYear = spr.SchoolYear
			AND ske.StudentIdentifierState = spr.StudentIdentifierState
			AND (ske.LEAIdentifierSeaAccountability = spr.LEAIdentifierSeaAccountability
				OR ske.SchoolIdentifierSea = spr.SchoolIdentifierSea)
			AND spr.RecordStartDateTime is not null
			AND @MemberDate BETWEEN spr.RecordStartDateTime AND ISNULL(spr.RecordEndDateTime, @SYEnd)
			
	WHERE @MemberDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEnd)
	AND rgls.GradeLevelCode IN (SELECT GradeLevel FROM @GradesList)

	--Handle the Race records to match the unduplicated code 
	IF OBJECT_ID('tempdb..#tempRacesUpdate') IS NOT NULL
		drop table #tempRacesUpdate

	--Update #c052Staging records for the same Lea/School to Multiple 
	SELECT 
		StudentIdentifierState
		, LeaIdentifierSeaAccountability
		, SchoolIdentifierSea
		, rdr.RaceCode
		, SchoolYear
	INTO #TempRacesUpdate
	FROM (
		SELECT 
			StudentIdentifierState
			, LeaIdentifierSeaAccountability
			, SchoolIdentifierSea
			, CASE 
				WHEN COUNT(OutputCode) > 1 THEN 'TwoOrMoreRaces'
				ELSE MAX(OutputCode)
			END as RaceCode
			, spr.SchoolYear
		FROM Staging.K12PersonRace spr
		JOIN Staging.SourceSystemReferenceData sssrd
			ON spr.RaceType = sssrd.InputCode
			AND spr.SchoolYear = sssrd.SchoolYear
			AND sssrd.TableName = 'RefRace'
		WHERE @MemberDate BETWEEN spr.RecordStartDateTime AND ISNULL(spr.RecordEndDateTime, @SYEnd)
		AND	OutputCode NOT IN ('TwoOrMoreRaces', 'DemographicRaceTwoOrMoreRaces')
		GROUP BY
			StudentIdentifierState
			, LeaIdentifierSeaAccountability
			, SchoolIdentifierSea
			, spr.SchoolYear
	) AS stagingRaces
	JOIN RDS.DimRaces rdr
		ON stagingRaces.RaceCode = rdr.RaceCode
	WHERE stagingRaces.RaceCode IN ('TwoOrMoreRaces', 'DemographicRaceTwoOrMoreRaces')

	UPDATE stg 
	SET RaceEdFactsCode = 'MU7'
	FROM #c052Staging stg
		INNER JOIN #TempRacesUpdate tru
			ON stg.StudentIdentifierState = tru.StudentIdentifierState
			AND stg.LeaIdentifierSeaAccountability = tru.LeaIdentifierSeaAccountability
			AND stg.SchoolIdentifierSea = tru.SchoolIdentifierSea
	WHERE stg.RaceEdFactsCode <> 'HI7'


	-------------------------------------------------
	-- Grades Offered
	-- FS052 only counts LEA/School students in grades the LEA/School offers (FS039).
	-- Mirrors Staging.Staging-to-BridgeOrganizationGradeLevels:
	--   School: the School's grades from Staging.OrganizationGradeOffered
	--   LEA:    the LEA's own grades if any are loaded in Staging,
	--           otherwise the grades of its Schools rolled up
	-------------------------------------------------
	IF OBJECT_ID('tempdb..#schGradesOffered') IS NOT NULL
	DROP TABLE #schGradesOffered

	IF OBJECT_ID('tempdb..#leaGradesOffered') IS NOT NULL
	DROP TABLE #leaGradesOffered

	SELECT DISTINCT
		sogo.OrganizationIdentifier AS SchoolIdentifierSea
		, rdgl.GradeLevelCode
	INTO #schGradesOffered
	FROM Staging.OrganizationGradeOffered sogo
	JOIN RDS.vwDimGradeLevels rdgl
		ON sogo.GradeOffered = rdgl.GradeLevelMap
		AND rdgl.GradeLevelTypeCode = '000131'
		AND rdgl.SchoolYear = sogo.SchoolYear
	WHERE sogo.SchoolYear = @SchoolYear
		AND sogo.OrganizationType = 'K12School'

	-- LEA grades rolled up from the LEA's Schools
	SELECT DISTINCT
		sko.LEAIdentifierSea AS LeaIdentifierSea
		, rdgl.GradeLevelCode
	INTO #leaGradesOffered
	FROM Staging.K12Organization sko
	JOIN Staging.OrganizationGradeOffered sogo
		ON sko.SchoolIdentifierSea = sogo.OrganizationIdentifier
	JOIN RDS.vwDimGradeLevels rdgl
		ON sogo.GradeOffered = rdgl.GradeLevelMap
		AND rdgl.GradeLevelTypeCode = '000131'
		AND rdgl.SchoolYear = sogo.SchoolYear
	WHERE sogo.SchoolYear = @SchoolYear

	-- LEA grades loaded directly in Staging replace the rolled up grades for that LEA
	IF OBJECT_ID('tempdb..#leaStagingGrades') IS NOT NULL
	DROP TABLE #leaStagingGrades

	SELECT DISTINCT
		sogo.OrganizationIdentifier AS LeaIdentifierSea
		, rdgl.GradeLevelCode
	INTO #leaStagingGrades
	FROM Staging.OrganizationGradeOffered sogo
	JOIN RDS.vwDimGradeLevels rdgl
		ON sogo.GradeOffered = rdgl.GradeLevelMap
		AND rdgl.GradeLevelTypeCode = '000131'
		AND rdgl.SchoolYear = sogo.SchoolYear
	WHERE sogo.SchoolYear = @SchoolYear
		AND sogo.OrganizationType = 'LEA'

	DELETE lgo
	FROM #leaGradesOffered lgo
	WHERE lgo.LeaIdentifierSea IN (SELECT LeaIdentifierSea FROM #leaStagingGrades)

	INSERT INTO #leaGradesOffered (LeaIdentifierSea, GradeLevelCode)
	SELECT LeaIdentifierSea, GradeLevelCode
	FROM #leaStagingGrades

	DROP TABLE #leaStagingGrades

	-- Students counted at the LEA level
	IF OBJECT_ID('tempdb..#c052StagingLea') IS NOT NULL
	DROP TABLE #c052StagingLea

	SELECT stg.*
	INTO #c052StagingLea
	FROM #c052Staging stg
	WHERE EXISTS (SELECT 1 FROM #leaGradesOffered lgo
					WHERE lgo.LeaIdentifierSea = stg.LEAIdentifierSeaAccountability
					AND lgo.GradeLevelCode = stg.GradeLevel)

	-- Students counted at the School level
	IF OBJECT_ID('tempdb..#c052StagingSch') IS NOT NULL
	DROP TABLE #c052StagingSch

	SELECT stg.*
	INTO #c052StagingSch
	FROM #c052Staging stg
	WHERE EXISTS (SELECT 1 FROM #schGradesOffered sgo
					WHERE sgo.SchoolIdentifierSea = stg.SchoolIdentifierSea
					AND sgo.GradeLevelCode = stg.GradeLevel)


	-------------------------------------------------
	-- Gather, evaluate & record the results
	-------------------------------------------------

		/**********************************************************************
		Test Case 1:
		CSA at the SEA level
		Student Count by:
			GradeLevel
			RaceEdFactsCode
			SexEdFactsCode
		***********************************************************************/
		SELECT
			GradeLevel,
			t.RaceEdFactsCode,
			SexEdFactsCode,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #SEA_CSA
		FROM #c052staging c
			LEFT JOIN (select cs.StudentIdentifierState,
							CASE WHEN isnull(rt.StudentIdentifierState, '') <> ''
								THEN 'MU7'
								ELSE cs.RaceEdFactsCode
							END AS RaceEdFactsCode
						from #c052Staging cs
							left join #TempRacesUpdate rt 
								on cs.StudentIdentifierState = rt.StudentIdentifierState
						) t
						on t.StudentIdentifierState = c.StudentIdentifierState 
		GROUP BY 
			GradeLevel,
			t.RaceEdFactsCode,
			SexEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'CSA SEA'
			,'GradeLevel ' + s.GradeLevel
				+ ' Race: ' + convert(varchar, s.RaceEdFactsCode) + '  ' 
				+ ' Sex: ' + s.SexEdFactsCode+ '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SEA_CSA s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.GradeLevel = rreksd.GRADELEVEL
			AND s.RaceEdFactsCode = rreksd.RACE			
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SEA'
			AND rreksd.CategorySetCode = 'CSA'

		DROP TABLE #SEA_CSA


		/**********************************************************************
		Test Case 2:
		CSA at the LEA level
		Student Count by:
			GradeLevel
			RaceEdFactsCode
			SexEdFactsCode
		***********************************************************************/
		SELECT
			LEAIdentifierSeaAccountability,
			GradeLevel,
			RaceEdFactsCode, 
			SexEdFactsCode,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #LEA_CSA
		FROM #c052StagingLea c
		GROUP BY 
			LEAIdentifierSeaAccountability,
			GradeLevel,
			RaceEdFactsCode,
			SexEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'CSA LEA'
			,'LEAIdentifierSeaAccountability: ' + s.LEAIdentifierSeaAccountability + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
				+ 'Race: ' + convert(varchar, s.RaceEdFactsCode) + '  ' 
				+ 'Sex: ' + s.SexEdFactsCode + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #LEA_CSA s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON
			s.LEAIdentifierSeaAccountability = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND s.RaceEdFactsCode = rreksd.RACE
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'LEA'
			AND rreksd.CategorySetCode = 'CSA'

		DROP TABLE #LEA_CSA

		/**********************************************************************
		Test Case 3:
		CSA at the School level
		Student Count by:
			GradeLevel
			RaceEdFactsCode
			SexEdFactsCode
		***********************************************************************/
		SELECT
			SchoolIdentifierSea,
			GradeLevel,
			RaceEdFactsCode,
			SexEdFactsCode,
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #SCH_CSA
		FROM #c052StagingSch
		GROUP BY 
			SchoolIdentifierSea,
			GradeLevel,
			RaceEdFactsCode,
			SexEdFactsCode

		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'CSA School'
			,'SchoolIdentifierSea: ' + s.SchoolIdentifierSea + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
				+ 'Race: ' + convert(varchar, s.RaceEdFactsCode) + '  ' 
				+ 'Sex: ' + s.SexEdFactsCode + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SCH_CSA s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.SchoolIdentifierSea = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND s.RaceEdFactsCode = rreksd.RACE
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SCH'
			AND rreksd.CategorySetCode = 'CSA'

		DROP TABLE #SCH_CSA


		/**********************************************************************
		Test Case 4:
		ST1 at the SEA level
		Student Count by:
			GradeLevel
			RaceEdFactsCode
		***********************************************************************/
		SELECT
			GradeLevel,
			t.RaceEdFactsCode,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #SEA_ST1
		FROM #c052staging c
			LEFT JOIN (select cs.StudentIdentifierState,
							CASE WHEN isnull(rt.StudentIdentifierState, '') <> ''
								THEN 'MU7'
								ELSE cs.RaceEdFactsCode
							END AS RaceEdFactsCode
						from #c052Staging cs
							left join #TempRacesUpdate rt 
								on cs.StudentIdentifierState = rt.StudentIdentifierState
						) t
						on t.StudentIdentifierState = c.StudentIdentifierState 
		GROUP BY 
			GradeLevel,
			t.RaceEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST1 SEA'
			,'GradeLevel ' + s.GradeLevel
				+ ' Race: ' + convert(varchar, s.RaceEdFactsCode)
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SEA_ST1 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.GradeLevel = rreksd.GRADELEVEL
			AND s.RaceEdFactsCode = rreksd.RACE			
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SEA'
			AND rreksd.CategorySetCode = 'ST1'

		DROP TABLE #SEA_ST1


		/**********************************************************************
		Test Case 5:
		ST2 at the LEA level
		Student Count by:
			GradeLevel
			RaceEdFactsCode
		***********************************************************************/
		SELECT
			LEAIdentifierSeaAccountability,
			GradeLevel,
			RaceEdFactsCode, 
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #LEA_ST1
		FROM #c052StagingLea c
		GROUP BY 
			LEAIdentifierSeaAccountability,
			GradeLevel,
			RaceEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST1 LEA'
			,'LEAIdentifierSeaAccountability: ' + s.LEAIdentifierSeaAccountability + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
				+ 'Race: ' + convert(varchar, s.RaceEdFactsCode)
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #LEA_ST1 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.LEAIdentifierSeaAccountability = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND s.RaceEdFactsCode = rreksd.RACE
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'LEA'
			AND rreksd.CategorySetCode = 'ST1'

		DROP TABLE #LEA_ST1

		/**********************************************************************
		Test Case 6:
		ST1 at the School level
		Student Count by:
			GradeLevel
			RaceEdFactsCode
		***********************************************************************/
		SELECT
			SchoolIdentifierSea,
			GradeLevel,
			RaceEdFactsCode,
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #SCH_ST1
		FROM #c052StagingSch
		GROUP BY 
			SchoolIdentifierSea,
			GradeLevel,
			RaceEdFactsCode

		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST1 School'
			,'SchoolIdentifierSea: ' + s.SchoolIdentifierSea + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
				+ 'Race: ' + convert(varchar, s.RaceEdFactsCode)
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SCH_ST1 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.SchoolIdentifierSea = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND s.RaceEdFactsCode = rreksd.RACE
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SCH'
			AND rreksd.CategorySetCode = 'ST1'

		DROP TABLE #SCH_ST1


		/**********************************************************************
		Test Case 7:
		ST2 at the SEA level
		Student Count by:
			GradeLevel
			SexEdFactsCode
		***********************************************************************/
		SELECT
			GradeLevel,
			SexEdFactsCode,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #SEA_ST2
		FROM #c052staging c
		GROUP BY 
			GradeLevel,
			SexEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST2 SEA'
			,'GradeLevel ' + s.GradeLevel
				+ ' Sex: ' + s.SexEdFactsCode
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SEA_ST2 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.GradeLevel = rreksd.GRADELEVEL
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SEA'
			AND rreksd.CategorySetCode = 'ST2'

		DROP TABLE #SEA_ST2


		/**********************************************************************
		Test Case 8:
		CSA at the LEA level
		Student Count by:
			GradeLevel
			SexEdFactsCode
		***********************************************************************/
		SELECT
			LEAIdentifierSeaAccountability,
			GradeLevel,
			SexEdFactsCode,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #LEA_ST2
		FROM #c052StagingLea c
		GROUP BY 
			LEAIdentifierSeaAccountability,
			GradeLevel,
			SexEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST2 LEA'
			,'LEAIdentifierSeaAccountability: ' + s.LEAIdentifierSeaAccountability + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
				+ 'Sex: ' + s.SexEdFactsCode + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #LEA_ST2 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.LEAIdentifierSeaAccountability = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'LEA'
			AND rreksd.CategorySetCode = 'ST2'

		DROP TABLE #LEA_ST2

		/**********************************************************************
		Test Case 9:
		CSA at the School level
		Student Count by:
			GradeLevel
			SexEdFactsCode
		***********************************************************************/
		SELECT
			SchoolIdentifierSea,
			GradeLevel,
			SexEdFactsCode,
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #SCH_ST2
		FROM #c052StagingSch
		GROUP BY 
			SchoolIdentifierSea,
			GradeLevel,
			SexEdFactsCode

		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST2 School'
			,'SchoolIdentifierSea: ' + s.SchoolIdentifierSea + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
				+ 'Sex: ' + s.SexEdFactsCode + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SCH_ST2 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.SchoolIdentifierSea = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SCH'
			AND rreksd.CategorySetCode = 'ST2'

		DROP TABLE #SCH_ST2


		/**********************************************************************
		Test Case 10:
		ST3 at the SEA level
		Student Count by:
			RaceEdFactsCode
			SexEdFactsCode
		***********************************************************************/
		SELECT
			t.RaceEdFactsCode,
			SexEdFactsCode,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #SEA_ST3
		FROM #c052staging c
			LEFT JOIN (select cs.StudentIdentifierState,
							CASE WHEN isnull(rt.StudentIdentifierState, '') <> ''
								THEN 'MU7'
								ELSE cs.RaceEdFactsCode
							END AS RaceEdFactsCode
						from #c052Staging cs
							left join #TempRacesUpdate rt 
								on cs.StudentIdentifierState = rt.StudentIdentifierState
						) t
						on t.StudentIdentifierState = c.StudentIdentifierState 
		GROUP BY 
			t.RaceEdFactsCode,
			SexEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST3 SEA'
			,'Race: ' + convert(varchar, s.RaceEdFactsCode) + '  ' 
				+ ' Sex: ' + s.SexEdFactsCode+ '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SEA_ST3 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.RaceEdFactsCode = rreksd.RACE			
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SEA'
			AND rreksd.CategorySetCode = 'ST3'

		DROP TABLE #SEA_ST3


		/**********************************************************************
		Test Case 11:
		ST3 at the LEA level
		Student Count by:
			RaceEdFactsCode
			SexEdFactsCode
		***********************************************************************/
		SELECT
			LEAIdentifierSeaAccountability,
			RaceEdFactsCode, 
			SexEdFactsCode,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #LEA_ST3
		FROM #c052StagingLea c
		GROUP BY 
			LEAIdentifierSeaAccountability,
			RaceEdFactsCode,
			SexEdFactsCode

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST3 LEA'
			,'LEAIdentifierSeaAccountability: ' + s.LEAIdentifierSeaAccountability + '  '
				+ 'Race: ' + convert(varchar, s.RaceEdFactsCode) + '  ' 
				+ 'Sex: ' + s.SexEdFactsCode + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #LEA_ST3 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON
			s.LEAIdentifierSeaAccountability = rreksd.OrganizationIdentifierSea			
			AND s.RaceEdFactsCode = rreksd.RACE
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'LEA'
			AND rreksd.CategorySetCode = 'ST3'

		DROP TABLE #LEA_ST3

		/**********************************************************************
		Test Case 12:
		ST3 at the School level
		Student Count by:
			RaceEdFactsCode
			SexEdFactsCode
		***********************************************************************/
		SELECT
			SchoolIdentifierSea,
			RaceEdFactsCode,
			SexEdFactsCode,
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #SCH_ST3
		FROM #c052StagingSch
		GROUP BY 
			SchoolIdentifierSea,
			RaceEdFactsCode,
			SexEdFactsCode

		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST3 School'
			,'SchoolIdentifierSea: ' + s.SchoolIdentifierSea + '  '
				+ 'Race: ' + convert(varchar, s.RaceEdFactsCode) + '  ' 
				+ 'Sex: ' + s.SexEdFactsCode + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SCH_ST3 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.SchoolIdentifierSea = rreksd.OrganizationIdentifierSea			
			AND s.RaceEdFactsCode = rreksd.RACE
			AND s.SexEdFactsCode = rreksd.SEX
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SCH'
			AND rreksd.CategorySetCode = 'ST3'

		DROP TABLE #SCH_ST3


		/**********************************************************************
		Test Case 13:
		ST4 at the SEA level
		Student Count by:
			GradeLevel
		***********************************************************************/
		SELECT
			GradeLevel,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #SEA_ST4
		FROM #c052staging c
		GROUP BY 
			GradeLevel

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST4 SEA'
			,'GradeLevel ' + s.GradeLevel + '  ' 
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SEA_ST4 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.GradeLevel = rreksd.GRADELEVEL
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SEA'
			AND rreksd.CategorySetCode = 'ST4'

		DROP TABLE #SEA_ST4


		/**********************************************************************
		Test Case 14:
		CSA at the LEA level
		Student Count by:
			GradeLevel
		***********************************************************************/
		SELECT
			LEAIdentifierSeaAccountability,
			GradeLevel,
			COUNT(DISTINCT c.StudentIdentifierState) AS StudentCount
		INTO #LEA_ST4
		FROM #c052StagingLea c
		GROUP BY 
			LEAIdentifierSeaAccountability,
			GradeLevel

		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST4 LEA'
			,'LEAIdentifierSeaAccountability: ' + s.LEAIdentifierSeaAccountability + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #LEA_ST4 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.LEAIdentifierSeaAccountability = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'LEA'
			AND rreksd.CategorySetCode = 'ST4'

		DROP TABLE #LEA_ST4

		/**********************************************************************
		Test Case 15:
		CSA at the School level
		Student Count by:
			GradeLevel
		***********************************************************************/
		SELECT
			SchoolIdentifierSea,
			GradeLevel,
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #SCH_ST4
		FROM #c052StagingSch
		GROUP BY 
			SchoolIdentifierSea,
			GradeLevel

		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT 
			@SqlUnitTestId
			,'ST4 School'
			,'SchoolIdentifierSea: ' + s.SchoolIdentifierSea + '  '
				+ 'Grade Level: ' + s.GradeLevel + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SCH_ST4 s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.SchoolIdentifierSea = rreksd.OrganizationIdentifierSea			
			AND s.GradeLevel = rreksd.GRADELEVEL
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SCH'
			AND rreksd.CategorySetCode = 'ST4'

		DROP TABLE #SCH_ST4



		/**********************************************************************
		Test Case 16:
		Total at the SEA level
		***********************************************************************/
		SELECT 
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #SEA_TOT
		FROM #c052staging 
		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT DISTINCT
			 @SqlUnitTestId
			,'TOT SEA'
			,'SEA Total'
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SEA_TOT s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SEA'
			AND rreksd.CategorySetCode = 'TOT'

		DROP TABLE #SEA_TOT


		/**********************************************************************
		Test Case 17:
		Total at the LEA level
		***********************************************************************/
		SELECT 
			s.LEAIdentifierSeaAccountability,
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #LEA_TOT
		FROM #c052StagingLea s
		LEFT JOIN #excludedLeas elea
		ON s.LeaIdentifierSeaAccountability = elea.LeaIdentifierSeaAccountability
		WHERE elea.LeaIdentifierSeaAccountability IS NULL -- exclude non reported LEAs
		GROUP BY 
			s.LEAIdentifierSeaAccountability
		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT DISTINCT
			 @SqlUnitTestId
			,'TOT LEA'
			,'LEAIdentifierSeaAccountability: ' + s.LEAIdentifierSeaAccountability + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #LEA_TOT s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.LEAIdentifierSeaAccountability = rreksd.OrganizationIdentifierSea
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'LEA'
			AND rreksd.CategorySetCode = 'TOT'

		DROP TABLE #LEA_TOT

		/**********************************************************************
		Test Case 18:
		Total at the SCH level
		***********************************************************************/
		SELECT 
			SchoolIdentifierSea,
			COUNT(DISTINCT StudentIdentifierState) AS StudentCount
		INTO #SCH_TOT
		FROM #c052StagingSch 
		GROUP BY 
			SchoolIdentifierSea
		
		INSERT INTO App.SqlUnitTestCaseResult (
			[SqlUnitTestId]
			,[TestCaseName]
			,[TestCaseDetails]
			,[ExpectedResult]
			,[ActualResult]
			,[Passed]
			,[TestDateTime]
		)
		SELECT DISTINCT
			 @SqlUnitTestId
			,'TOT School'
			,'SchoolIdentifierSea: ' + s.SchoolIdentifierSea + '  '
			,s.StudentCount
			,rreksd.StudentCount
			,CASE WHEN s.StudentCount = ISNULL(rreksd.StudentCount, -1) THEN 1 ELSE 0 END
			,GETDATE()
		FROM #SCH_TOT s
		INNER JOIN RDS.ReportEDFactsK12StudentCounts rreksd 
			ON s.SchoolIdentifierSea = rreksd.OrganizationIdentifierSea
			AND rreksd.ReportCode = '052' 
			AND rreksd.ReportYear = @SchoolYear
			AND rreksd.ReportLevel = 'SCH'
			AND rreksd.CategorySetCode = 'TOT'

		DROP TABLE #SCH_TOT
		
	-- IF THE TEST PRODUCES NO RESULTS INSERT A RECORD TO INDICATE THIS
	if not exists 
		(select top 1 * 
			from app.sqlunittest t
				inner join app.SqlUnitTestCaseResult r
					on t.SqlUnitTestId = r.SqlUnitTestId
			where t.SqlUnitTestId = @SqlUnitTestId
		)
	begin
		INSERT INTO App.SqlUnitTestCaseResult (
			SqlUnitTestId
			, TestCaseName
			, TestCaseDetails
			, ExpectedResult
			, ActualResult
			, Passed
			, TestDateTime
		)
		SELECT DISTINCT
			@SqlUnitTestId
			, 'NO TEST RESULTS'
			, 'NO TEST RESULTS'
			, -1
			, -1
			, NULL
			, GETDATE()
	end

	--check the results
	--select *
	--from App.SqlUnitTestCaseResult sr
	--	inner join App.SqlUnitTest s
	--		on s.SqlUnitTestId = sr.SqlUnitTestId
	--where s.UnitTestName like '%052%'
	--and passed = 0
	--and convert(date, TestDateTime) = convert(date, GETDATE())

END
