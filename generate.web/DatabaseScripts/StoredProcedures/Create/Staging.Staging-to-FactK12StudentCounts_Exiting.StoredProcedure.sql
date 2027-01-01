/**********************************************************************
Author: AEM Corp
Date:	3/1/2022
Description: Migrates Exiting Data from Staging to RDS.FactK12StudentCounts

NOTE: This Stored Procedure processes files: 009
************************************************************************/
CREATE PROCEDURE  [Staging].[Staging-to-FactK12StudentCounts_Exiting] 
	@SchoolYear SMALLINT
	, @StudentIdentifierState VARCHAR(100) = NULL
	, @DebugMode BIT = 0
AS

BEGIN
	 --SET NOCOUNT ON added to prevent extra result sets from interfering with SELECT statements.
	SET NOCOUNT ON;

	IF @DebugMode = 1 AND ISNULL(@StudentIdentifierState, '') = ''
	BEGIN
		;THROW 50000, 'StudentIdentifierState is required when DebugMode is enabled.', 1;
	END

	-- Drop temp tables.  This allows for running the procedure as a script while debugging
	IF OBJECT_ID(N'tempdb..#Facts') IS NOT NULL DROP TABLE #Facts
	IF OBJECT_ID(N'tempdb..#vwRaces') IS NOT NULL DROP TABLE #vwRaces
	IF OBJECT_ID(N'tempdb..#uniqueLEAs') IS NOT NULL DROP TABLE #uniqueLEAs

    BEGIN TRY

		DECLARE 
		@FactTypeId INT,
		@SchoolYearId int,
		@ChildCountDate date,
		@PreviousChildCountDate date,
		@SYStartDate DATE,
		@SYEndDate DATE,
		@UsesDefaultReferenceDates VARCHAR(10),
		@ToggleStartDate DATE,
		@ToggleEndDate DATE
		
	--Setting variables to be used in the select statements
		SELECT @SchoolYearId = DimSchoolYearId 
		FROM RDS.DimSchoolYears
		WHERE SchoolYear = @SchoolYear

	-- Get Child Count Date
		SELECT @ChildCountDate = tr.ResponseValue
		FROM App.ToggleQuestions tq
		JOIN App.ToggleResponses tr
			ON tq.ToggleQuestionId = tr.ToggleQuestionId
		WHERE tq.EmapsQuestionAbbrv = 'CHDCTDTE'
						
		SELECT @ChildCountDate = CAST(CAST(@SchoolYear - 1 AS CHAR(4)) + '-' + CAST(MONTH(@ChildCountDate) AS VARCHAR(2)) + '-' + CAST(DAY(@ChildCountDate) AS VARCHAR(2)) AS DATE)
		SELECT @PreviousChildCountDate = CAST(CAST(@SchoolYear - 2 AS CHAR(4)) + '-' + CAST(MONTH(@ChildCountDate) AS VARCHAR(2)) + '-' + CAST(DAY(@ChildCountDate) AS VARCHAR(2)) AS DATE)

	-- Get Reference Period Dates, using Toggle to override if the state uses a custom reference period
		-- Default date range

		SELECT @SchoolYearId = DimSchoolYearId 
		FROM RDS.DimSchoolYears
		WHERE SchoolYear = @SchoolYear

		SET @SYStartDate = staging.GetFiscalYearStartDate(@SchoolYear)
		SET @SYEndDate = staging.GetFiscalYearEndDate(@SchoolYear)

		-- Custom date range
		SELECT @UsesDefaultReferenceDates = tr.ResponseValue
		FROM App.ToggleQuestions tq
		JOIN App.ToggleResponses tr
			ON tq.ToggleQuestionId = tr.ToggleQuestionId
		WHERE tq.EmapsQuestionAbbrv = 'DEFEXREFPER'

		IF (@UsesDefaultReferenceDates = 'false') 
		BEGIN
			SELECT @ToggleStartDate = tr.ResponseValue
			FROM App.ToggleQuestions tq
			JOIN App.ToggleResponses tr
				ON tq.ToggleQuestionId = tr.ToggleQuestionId
			WHERE tq.EmapsQuestionAbbrv = 'DEFEXREFDTESTART'

			SELECT @ToggleEndDate = tr.ResponseValue
			FROM App.ToggleQuestions tq
			JOIN App.ToggleResponses tr
				ON tq.ToggleQuestionId = tr.ToggleQuestionId
			WHERE tq.EmapsQuestionAbbrv = 'DEFEXREFDTEEND'

			SELECT @SYStartDate = CAST(CAST(@SchoolYear - 1 AS CHAR(4)) + '-' + CAST(MONTH(@ToggleStartDate) AS VARCHAR(2)) + '-' + CAST(DAY(@ToggleStartDate) AS VARCHAR(2)) AS DATE)
			SELECT @SYEndDate = CAST(CAST(@SchoolYear AS CHAR(4)) + '-' + CAST(MONTH(@ToggleEndDate) AS VARCHAR(2)) + '-' + CAST(DAY(@ToggleEndDate) AS VARCHAR(2)) AS DATE)

		END 

	-- No longer using #dimPeople temp table - direct join to DimPeople_Current

	--Create the temp tables (and any relevant indexes) needed for this domain
		SELECT * 
		INTO #vwRaces 
		FROM RDS.vwDimRaces
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwRaces ON #vwRaces (RaceMap);

	--Set the correct Fact Type
		SELECT @FactTypeId = DimFactTypeId 
		FROM rds.DimFactTypes
		WHERE FactTypeCode = 'exiting'

		IF OBJECT_ID('tempdb..#Facts') IS NOT NULL 
			DROP TABLE #Facts

	--Create and load #Facts temp table
		CREATE TABLE #Facts (
			StagingId									int not null
			, SchoolYearId								int null
			, FactTypeId								int null
			, GradeLevelId								int null
			, AgeId										int null
			, RaceId									int null
			, K12DemographicId							int null
			, StudentCount								int null
			, SEAId										int null
			, IEUId										int null
			, LEAId										int null
			, K12SchoolId								int null
			, K12Student_CurrentId						int null
			, IdeaPartBStatusId							int null
			, LanguageId								int null
			, MigrantStatusId							int null
			, K12StudentStatusId						int null
			, TitleIStatusId							int null
			, TitleIIIStatusId							int null
			, AttendanceId								int null
			, CohortStatusId							int null
			, NOrDStatusId								int null
			, CTEStatusId								int null
			, K12EnrollmentStatusId						int null
			, EnglishLearnerStatusId					int null
			, HomelessnessStatusId						int null
			, EconomicallyDisadvantagedStatusId			int null
			, FosterCareStatusId						int null
			, ImmigrantStatusId							int null
			, PrimaryDisabilityTypeId					int null

			, SpecialEducationServicesExitDateId		int null
			, MigrantStudentQualifyingArrivalDateId		int null
			, LastQualifyingMoveDateId					int null
		)

		INSERT INTO #Facts
		SELECT
			sppse.Id															StagingId
			, rsy.DimSchoolYearId												SchoolYearId
			, @FactTypeId														FactTypeId
			, -1																GradeLevelId
			, rda.DimAgeId														AgeId
			, ISNULL(rdr.DimRaceId, -1)											RaceId
			, ISNULL(rdkd.DimK12DemographicId, -1)								K12DemographicId
			, 1																	StudentCount
			, ISNULL(rds.DimSeaId, -1)											SEAId
			, -1																IEUId
			, ISNULL(rdl.DimLeaID, -1)											LEAId
			, ISNULL(rdksch.DimK12SchoolId, -1)									K12SchoolId
			, ISNULL(rdpc.DimPersonId, -1)										K12Student_CurrentId
			, -1																IdeaPartBStatusId
			, -1																LanguageId
			, -1																MigrantStatusId
			, -1																K12StudentStatusId
			, -1																TitleIStatusId
			, -1																TitleIIIStatusId
			, -1																AttendanceId
			, -1																CohortStatusId
			, -1																NOrDStatusId
			, -1																CTEStatusId
			, -1																K12EnrollmentStatusId
			, -1 																EnglishLearnerStatusId
			, -1																HomelessnessStatusId
			, -1																EconomicallyDisadvantagedStatusId
			, -1																FosterCareStatusId
			, -1																ImmigrantStatusId
			, -1																PrimaryDisabilityTypeId
			, ISNULL(rds.Get_DimDate(sppse.ProgramParticipationExitDate), -1)	SpecialEducationServicesExitDateId
			, -1																MigrantStudentQualifyingArrivalDateId
			, -1																LastQualifyingMoveDateId

		FROM Staging.ProgramParticipationSpecialEducation sppse
	--enrollment
		JOIN Staging.K12Enrollment ske
			ON ske.SchoolYear = sppse.SchoolYear		
			AND ske.StudentIdentifierState = sppse.StudentIdentifierState
			AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppse.LeaIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppse.SchoolIdentifierSea, '')
			AND sppse.ProgramParticipationExitDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
		JOIN RDS.DimSchoolYears rsy
			ON ske.SchoolYear = rsy.SchoolYear
	--sea	
		JOIN RDS.DimSeas rds
			ON sppse.ProgramParticipationExitDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)
	--dimpeople	(rds) - direct join to DimPeople_Current
		LEFT JOIN RDS.DimPeople_Current rdpc
			ON ske.StudentIdentifierState = rdpc.K12StudentStudentIdentifierState
			AND ISNULL(ske.Birthdate, '1900-01-01') = ISNULL(rdpc.BirthDate, '1900-01-01')
			AND rdpc.IsActiveK12Student = 1
	--demographics
		JOIN RDS.vwDimK12Demographics rdkd
 			ON rsy.SchoolYear = rdkd.SchoolYear
			AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
	--age	
		JOIN RDS.DimAges rda
			ON RDS.Get_Age(ske.Birthdate, IIF(sppse.ProgramParticipationExitDate < @ChildCountDate, @PreviousChildCountDate, @ChildCountDate)) = rda.AgeValue
	--lea	
		LEFT JOIN RDS.DimLeas rdl
			ON ske.LeaIdentifierSeaAccountability = rdl.LeaIdentifierSea
			AND sppse.ProgramParticipationExitDate BETWEEN rdl.RecordStartDateTime AND ISNULL(rdl.RecordEndDateTime, @SYEndDate)
	--school
		LEFT JOIN RDS.DimK12Schools rdksch
			ON ske.SchoolIdentifierSea = rdksch.SchoolIdentifierSea
			AND sppse.ProgramParticipationExitDate BETWEEN rdksch.RecordStartDateTime AND ISNULL(rdksch.RecordEndDateTime, @SYEndDate)
	--race
		LEFT JOIN RDS.vwUnduplicatedRaceMap spr
			ON ske.SchoolYear = spr.SchoolYear
			AND ske.StudentIdentifierState = spr.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability,'') = ISNULL(spr.LeaIdentifierSeaAccountability,'')
			AND ISNULL(ske.SchoolIdentifierSea,'') = ISNULL(spr.SchoolIdentifierSea,'')
		LEFT JOIN #vwRaces rdr
			ON ISNULL(rdr.RaceMap, rdr.RaceCode) =
				CASE
					when ske.HispanicLatinoEthnicity = 1 then 'HispanicorLatinoEthnicity'
					WHEN spr.RaceMap IS NOT NULL THEN spr.RaceMap
					ELSE 'Missing'
				END
				AND rsy.SchoolYear = rdr.SchoolYear
		WHERE sppse.ProgramParticipationExitDate IS NOT NULL		
			AND (@DebugMode = 0 OR (sppse.StudentIdentifierState = @StudentIdentifierState AND sppse.SchoolYear = @SchoolYear))

		IF @DebugMode = 1
		BEGIN
			SELECT
				@StudentIdentifierState AS StudentIdentifierState
				, sppse.Id AS ProgramParticipationSpecialEducationStagingId
				, CASE WHEN sppse.Id IS NULL THEN 0 ELSE 1 END AS FoundInProgramParticipationSpecialEducation
				, CASE WHEN EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = sppse.Id) THEN 1 ELSE 0 END AS MadeItIntoFacts
				, CASE
					WHEN sppse.Id IS NULL THEN 'Staging.ProgramParticipationSpecialEducation'
					WHEN sppse.ProgramParticipationExitDate IS NULL THEN 'WHERE ProgramParticipationExitDate IS NOT NULL'
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.K12Enrollment ske
						WHERE ske.SchoolYear = sppse.SchoolYear
							AND ske.StudentIdentifierState = sppse.StudentIdentifierState
							AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppse.LeaIdentifierSeaAccountability, '')
							AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppse.SchoolIdentifierSea, '')
							AND sppse.ProgramParticipationExitDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
					) THEN 'JOIN Staging.K12Enrollment'
					WHEN NOT EXISTS (SELECT 1 FROM RDS.DimSchoolYears rsy WHERE sppse.SchoolYear = rsy.SchoolYear) THEN 'JOIN RDS.DimSchoolYears'
					WHEN NOT EXISTS (SELECT 1 FROM RDS.DimSeas rds WHERE sppse.ProgramParticipationExitDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)) THEN 'JOIN RDS.DimSeas'
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.K12Enrollment ske
						JOIN RDS.vwDimK12Demographics rdkd
							ON sppse.SchoolYear = rdkd.SchoolYear
							AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
						WHERE ske.SchoolYear = sppse.SchoolYear
							AND ske.StudentIdentifierState = sppse.StudentIdentifierState
							AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppse.LeaIdentifierSeaAccountability, '')
							AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppse.SchoolIdentifierSea, '')
							AND sppse.ProgramParticipationExitDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
					) THEN 'JOIN RDS.vwDimK12Demographics'
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.K12Enrollment ske
						JOIN RDS.DimAges rda
							ON RDS.Get_Age(ske.Birthdate, IIF(sppse.ProgramParticipationExitDate < @ChildCountDate, @PreviousChildCountDate, @ChildCountDate)) = rda.AgeValue
						WHERE ske.SchoolYear = sppse.SchoolYear
							AND ske.StudentIdentifierState = sppse.StudentIdentifierState
							AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppse.LeaIdentifierSeaAccountability, '')
							AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppse.SchoolIdentifierSea, '')
							AND sppse.ProgramParticipationExitDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
					) THEN 'JOIN RDS.DimAges'
					WHEN NOT EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = sppse.Id) THEN 'Unknown - all required joins matched but no #Facts row was inserted'
					ELSE 'Inserted into #Facts'
				END AS DebugResult
				, (SELECT COUNT(1) FROM #Facts) AS FactsRowsForStudent
				, CASE WHEN sppse.ProgramParticipationExitDate IS NOT NULL THEN 1 ELSE 0 END AS PassedProgramParticipationExitDateFilter
				, CASE WHEN EXISTS (
					SELECT 1
					FROM Staging.K12Enrollment ske
					WHERE ske.SchoolYear = sppse.SchoolYear
						AND ske.StudentIdentifierState = sppse.StudentIdentifierState
						AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppse.LeaIdentifierSeaAccountability, '')
						AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppse.SchoolIdentifierSea, '')
						AND sppse.ProgramParticipationExitDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
				) THEN 1 ELSE 0 END AS MatchedK12Enrollment
				, CASE WHEN EXISTS (SELECT 1 FROM RDS.DimSchoolYears rsy WHERE sppse.SchoolYear = rsy.SchoolYear) THEN 1 ELSE 0 END AS MatchedDimSchoolYears
				, CASE WHEN EXISTS (SELECT 1 FROM RDS.DimSeas rds WHERE sppse.ProgramParticipationExitDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)) THEN 1 ELSE 0 END AS MatchedDimSeas
			FROM (SELECT @StudentIdentifierState AS StudentIdentifierState) debugStudent
			LEFT JOIN Staging.ProgramParticipationSpecialEducation sppse
				ON sppse.StudentIdentifierState = debugStudent.StudentIdentifierState
				AND sppse.SchoolYear = @SchoolYear
			ORDER BY sppse.Id

			RETURN
		END

--NOTE: The application of this rule is being discussed and will be addressed in a future release.  For now, the rule is being commented out.
	--Add condition that the student was in SPED at the beginning of the reporting period CIID-4693
--		AND sppse.ProgramParticipationStartDate <= @SYStartDate

	--Get a unique set of Lea IDs to match against for Title I and Migrant update
		IF OBJECT_ID('tempdb..#uniqueLEAs') IS NOT NULL 
			DROP TABLE #uniqueLEAs		

		CREATE TABLE #uniqueLEAs (
			  LeaIdentifierSea					VARCHAR(50)
			, LEA_RecordStartDateTime			DATETIME
			, LEA_RecordEndDateTime				DATETIME
			, LEA_TitleIProgramType				VARCHAR(50)
			, LEA_TitleIinstructionalService	VARCHAR(50)
			, LEA_K12LeaTitleISupportService	VARCHAR(50)
		)

		INSERT INTO #uniqueLEAs
		SELECT DISTINCT LeaIdentifierSea, LEA_RecordStartDateTime, LEA_RecordEndDateTime
			, LEA_TitleIProgramType, LEA_TitleIinstructionalService, LEA_K12LeaTitleISupportService
		FROM Staging.K12Organization
		WHERE LEA_IsReportedFederally = 1
		
	--Update the #Facts table with IDEA data
		UPDATE #Facts
		SET   IdeaPartBStatusId = ISNULL(rdis.DimIdeaPartBStatusId, -1)
			, PrimaryDisabilityTypeId = ISNULL(rdidt.DimIdeaDisabilityTypeId, -1)
		FROM #Facts fact
		JOIN Staging.ProgramParticipationSpecialEducation sppse
			ON fact.StagingId = sppse.Id
			AND sppse.SchoolYear = @SchoolYear
		JOIN Staging.IdeaDisabilityType sidt	
			ON sppse.SchoolYear = sidt.SchoolYear		
			AND sidt.StudentIdentifierState = sppse.StudentIdentifierState
			AND ISNULL(sidt.LeaIdentifierSeaAccountability, '') = ISNULL(sppse.LeaIdentifierSeaAccountability, '')
			AND ISNULL(sidt.SchoolIdentifierSea, '') = ISNULL(sppse.SchoolIdentifierSea, '')
			AND sidt.IsPrimaryDisability = 1
			AND sppse.ProgramParticipationExitDate BETWEEN sidt.RecordStartDateTime AND ISNULL(sidt.RecordEndDateTime, @SYEndDate)
		JOIN RDS.vwDimIdeaPartBStatuses rdis
			ON  ISNULL(sppse.SpecialEducationExitReason, 'MISSING') = ISNULL(rdis.SpecialEducationExitReasonMap, rdis.SpecialEducationExitReasonCode)
			AND IdeaIndicatorCode = 'Yes'
			AND rdis.IdeaEducationalEnvironmentForSchoolAgeCode = 'MISSING'
			AND rdis.IdeaEducationalEnvironmentForEarlyChildhoodCode = 'MISSING'
		JOIN RDS.vwDimIdeaDisabilityTypes rdidt
			ON sidt.SchoolYear = rdidt.SchoolYear
			AND ISNULL(sidt.IdeaDisabilityTypeCode, 'MISSING') = ISNULL(rdidt.IdeaDisabilityTypeMap, rdidt.IdeaDisabilityTypeCode)
			AND sidt.IsPrimaryDisability = 1

	--Update the #Facts table with EL data
		UPDATE #Facts
		SET	EnglishLearnerStatusId								= ISNULL(rdels.DimEnglishLearnerStatusId, -1) 				
		FROM #Facts fact
		JOIN Staging.ProgramParticipationSpecialEducation sppse
			ON fact.StagingId = sppse.Id
			AND sppse.SchoolYear = @SchoolYear
		JOIN Staging.PersonStatus el 
			ON sppse.SchoolYear = el.SchoolYear		
			AND sppse.StudentIdentifierState = el.StudentIdentifierState
			AND ISNULL(sppse.LeaIdentifierSeaAccountability, '') = ISNULL(el.LeaIdentifierSeaAccountability, '')
			AND ISNULL(sppse.SchoolIdentifierSea, '') = ISNULL(el.SchoolIdentifierSea, '')
			AND sppse.ProgramParticipationExitDate BETWEEN el.EnglishLearner_StatusStartDate AND ISNULL(el.EnglishLearner_StatusExitDate, @SYEndDate)
		JOIN RDS.vwDimEnglishLearnerStatuses rdels
			ON ISNULL(CAST(el.EnglishLearnerStatus AS SMALLINT), -1) = ISNULL(rdels.EnglishLearnerStatusMap, -1)
			AND PerkinsEnglishLearnerStatusCode = 'MISSING'

	--Clear the Fact table of the data about to be migrated  
		IF ISNULL(@DebugMode, 0) = 0
		BEGIN
			DELETE RDS.FactK12StudentCounts
			WHERE SchoolYearId = @SchoolYearId
				AND FactTypeId = @FactTypeId
		END

	--Final insert into RDS.FactK12StudentCounts table
		INSERT INTO RDS.FactK12StudentCounts (
			[SchoolYearId]
			, [FactTypeId]
			, [GradeLevelId]
			, [AgeId]
			, [RaceId]
			, [K12DemographicId]
			, [StudentCount]
			, [SEAId]
			, [IEUId]
			, [LEAId]
			, [K12SchoolId]
			, [K12Student_CurrentId]
			, [IdeaPartBStatusId]
			, [LanguageId]
			, [MigrantStatusId]
			, [TitleIStatusId]
			, [TitleIIIStatusId]
			, [AttendanceId]
			, [CohortStatusId]
			, [NOrDStatusId]
			, [CTEStatusId]
			, [K12EnrollmentStatusId]
			, [EnglishLearnerStatusId]
			, [HomelessnessStatusId]
			, [EconomicallyDisadvantagedStatusId]
			, [FosterCareStatusId]
			, [ImmigrantStatusId]
			, [PrimaryDisabilityTypeId]
			, [SpecialEducationServicesExitDateId]
			, [MigrantStudentQualifyingArrivalDateId]
			, [LastQualifyingMoveDateId]
		)
		SELECT 
			[SchoolYearId]
			, [FactTypeId]
			, [GradeLevelId]
			, [AgeId]
			, [RaceId]
			, [K12DemographicId]
			, [StudentCount]
			, [SEAId]
			, [IEUId]
			, [LEAId]
			, [K12SchoolId]
			, [K12Student_CurrentId]
			, [IdeaPartBStatusId]
			, [LanguageId]
			, [MigrantStatusId]
			, [TitleIStatusId]
			, [TitleIIIStatusId]
			, [AttendanceId]
			, [CohortStatusId]
			, [NOrDStatusId]
			, [CTEStatusId]
			, [K12EnrollmentStatusId]
			, [EnglishLearnerStatusId]
			, [HomelessnessStatusId]
			, [EconomicallyDisadvantagedStatusId]
			, [FosterCareStatusId]
			, [ImmigrantStatusId]
			, [PrimaryDisabilityTypeId]
			, [SpecialEducationServicesExitDateId]
			, [MigrantStudentQualifyingArrivalDateId]
			, [LastQualifyingMoveDateId]
		FROM #Facts

		ALTER INDEX ALL ON RDS.FactK12StudentCounts REBUILD

	END TRY
	BEGIN CATCH
			insert into app.DataMigrationHistories
		(DataMigrationHistoryDate, DataMigrationTypeId, DataMigrationHistoryMessage) 
		values	(getutcdate(), 2, 'ERROR: ' + ERROR_MESSAGE())
	END CATCH

END