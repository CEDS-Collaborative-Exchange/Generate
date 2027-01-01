/**********************************************************************************
Author: AEM Corp
Date:	2/20/2023
Description: Migrates Title III EL SY Data from Staging to RDS.FactK12StudentCounts

NNOTE: This Stored Procedure processes files: 116 (as of 2023), 045, 204 (retired)
***********************************************************************************/
CREATE PROCEDURE [Staging].[Staging-to-FactK12StudentCounts_TitleIIIELSY]
	@SchoolYear SMALLINT
	, @StudentIdentifierState VARCHAR(100) = NULL
	, @DebugMode BIT = 0
AS

BEGIN
	-- SET NOCOUNT ON added to prevent extra result sets from interfering with SELECT statements.
	SET NOCOUNT ON;

	IF @DebugMode = 1 AND ISNULL(@StudentIdentifierState, '') = ''
	BEGIN
		;THROW 50000, 'StudentIdentifierState is required when DebugMode is enabled.', 1;
	END

	-- Drop temp tables.  This allows for running the procedure as a script while debugging
	IF OBJECT_ID(N'tempdb..#vwTitleIIIStatuses') IS NOT NULL DROP TABLE #vwTitleIIIStatuses
	IF OBJECT_ID(N'tempdb..#vwRaces') IS NOT NULL DROP TABLE #vwRaces
	IF OBJECT_ID(N'tempdb..#vwUnduplicatedRaceMap') IS NOT NULL DROP TABLE #vwUnduplicatedRaceMap
	IF OBJECT_ID(N'tempdb..#vwEnglishLearnerStatuses') IS NOT NULL DROP TABLE #vwEnglishLearnerStatuses
	IF OBJECT_ID(N'tempdb..#vwLanguages') IS NOT NULL DROP TABLE #vwLanguages
	IF OBJECT_ID(N'tempdb..#vwGradeLevels') IS NOT NULL DROP TABLE #vwGradeLevels
	IF OBJECT_ID(N'tempdb..#vwIdeaStatuses') IS NOT NULL DROP TABLE #vwIdeaStatuses
	IF OBJECT_ID(N'tempdb..#vwImmigrantStatuses') IS NOT NULL DROP TABLE #vwImmigrantStatuses

	BEGIN TRY

		DECLARE 
		@FactTypeId INT,
		@SchoolYearId INT,
		@SYStartDate DATE,
		@SYEndDate DATE,
		@ReportingDate DATE,
		@MembershipDate DATE
		
		SELECT @SchoolYearId = DimSchoolYearId 
		FROM RDS.DimSchoolYears
		WHERE SchoolYear = @SchoolYear

		SET @SYStartDate = staging.GetFiscalYearStartDate(@SchoolYear)
		SET @SYEndDate = staging.GetFiscalYearEndDate(@SchoolYear)

		/* File Spec 116 as of 2023 change this to be School Year - Any 12-month reporting period 		*/
		IF @SchoolYear < 2023
		BEGIN
			--Reporting Date is the closest school day to Oct 1 according to the file spec
			DECLARE @testDate datetime
			SELECT @testDate = CAST(CAST(@SchoolYear - 1 AS CHAR(4)) + '-' + '10-01' AS DATE)
		
			SELECT @ReportingDate = 
				CASE DATEPART(DW, @testDate)
					WHEN 1 THEN (SELECT DATEADD(day, 1, @testDate))
					WHEN 7 THEN (SELECT DATEADD(day, -1, @testDate))
					ELSE @testDate
				END	

			SELECT @SYStartDate = @ReportingDate, @SYEndDate = @ReportingDate
		END

	-- No longer using #dimPeople temp table - direct join to DimPeople_Current

	--Get the Membership date from Toggle (if set)
		SELECT @SchoolYearId = DimSchoolYearId 
		FROM RDS.DimSchoolYears
		WHERE SchoolYear = @SchoolYear

		SELECT @MembershipDate = tr.ResponseValue
		FROM App.ToggleQuestions tq
		JOIN App.ToggleResponses tr
			ON tq.ToggleQuestionId = tr.ToggleQuestionId
		WHERE tq.EmapsQuestionAbbrv = 'MEMBERDTE'
 
		IF ISNULL(@MembershipDate, '') = ''
		BEGIN
			SELECT @MembershipDate = CAST(CAST(@SchoolYear - 1 AS CHAR(4)) + '-10-01' AS DATE)
		END
		ELSE 
		BEGIN
			SELECT @MembershipDate = CAST(CAST(@SchoolYear - 1 AS CHAR(4)) + '-' + CAST(MONTH(@MembershipDate) AS VARCHAR(2)) + '-' + CAST(DAY(@MembershipDate) AS VARCHAR(2)) AS DATE)
		END

	--Create the temp tables (and any relevant indexes) needed for this domain
		SELECT *
		INTO #vwIdeaStatuses
		FROM RDS.vwDimIdeaPartBStatuses
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwIdeaStatuses 
			ON #vwIdeaStatuses (IdeaIndicatorMap, IdeaEducationalEnvironmentForSchoolageMap);

		SELECT * INTO #vwTitleIIIStatuses
		FROM RDS.vwDimTitleIIIStatuses 
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwTitleIIIStatuses 
			ON #vwTitleIIIStatuses (TitleIIIImmigrantParticipationStatusMap, ProficiencyStatusMap, TitleIIIAccountabilityProgressStatusMap, TitleIIILanguageInstructionProgramTypeMap);

		SELECT * INTO #vwImmigrantStatuses
		FROM RDS.vwDimImmigrantStatuses 
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwImmigrantStatuses 
			ON #vwImmigrantStatuses (TitleIIIImmigrantStatusMap, TitleIIIImmigrantParticipationStatusMap);

		SELECT *
		INTO #vwGradeLevels
		FROM RDS.vwDimGradeLevels
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwGradeLevels 
			ON #vwGradeLevels (GradeLevelTypeDescription, GradeLevelMap);

		SELECT *
		INTO #vwEnglishLearnerStatuses
		FROM RDS.vwDimEnglishLearnerStatuses
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwEnglishLearnerStatuses
			ON #vwEnglishLearnerStatuses (EnglishLearnerStatusCode, PerkinsEnglishLearnerStatusCode)

		SELECT min(DimLanguageId) DimLanguageId, SchoolYear, Iso6392LanguageCodeCode, Iso6392LanguageMap -- Using min(DimLanguageId) for now because there are duplicates in the Dim table.  This is being corrected.
		INTO #vwLanguages
		FROM RDS.vwDimLanguages
		WHERE SchoolYear = @SchoolYear
		AND isnull(Iso6392LanguageMap, '') <> ''  
		GROUP BY SchoolYear, Iso6392LanguageCodeCode, Iso6392LanguageMap

		CREATE CLUSTERED INDEX ix_tempvwLanguages
			ON #vwLanguages (Iso6392LanguageCodeCode);

		SELECT * 
		INTO #vwRaces 
		FROM RDS.vwDimRaces
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwRaces 
			ON #vwRaces (RaceMap);

		SELECT * 
		INTO #vwUnduplicatedRaceMap 
		FROM RDS.vwUnduplicatedRaceMap
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwUnduplicatedRaceMap ON #vwUnduplicatedRaceMap (StudentIdentifierState, LeaIdentifierSeaAccountability, SchoolIdentifierSea, RaceMap);

		--Set the correct Fact Type
		SELECT @FactTypeId = DimFactTypeId 
		FROM rds.DimFactTypes
		WHERE FactTypeCode = 'TitleIIIELSY' -- DimFactTypeId = 10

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
			, DisabilityStatusId						int null
			, LanguageId								int null
			, MigrantStatusId							int null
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
		SELECT DISTINCT
			ske.id												StagingId							
			, rsy.DimSchoolYearId								SchoolYearId
			, @FactTypeId										FactTypeId							
			, ISNULL(rgls.DimGradeLevelId, -1)					GradeLevelId							
			, ISNULL(rda.DimAgeId, -1)							AgeId
			, ISNULL(rdr.DimRaceId, -1)							RaceId								
			, -1												K12DemographicId						
			, 1													StudentCount							
			, ISNULL(rds.DimSeaId, -1)							SEAId									
			, -1												IEUId									
			, ISNULL(rdl.DimLeaID, -1)							LEAId									
			, ISNULL(rdksch.DimK12SchoolId, -1)					K12SchoolId							
			, ISNULL(rdpc.DimPersonId, -1)						K12Student_CurrentId							
			, -1												IdeaPartBStatusId
			, -1												DisabilityStatusId							
			, ISNULL(rdvl.DimLanguageId, -1)					LanguageId							
			, -1												MigrantStatusId						
			, -1												TitleIStatusId						
			, isnull(rdt3s.DimTitleIIIStatusId, -1)				TitleIIIStatusId						
			, -1												AttendanceId							
			, -1												CohortStatusId						
			, -1 												NOrDStatusId							
			, -1												CTEStatusId							
			, -1												K12EnrollmentStatusId					
			, isnull(rdels.DimEnglishLearnerStatusId, -1)		EnglishLearnerStatusId
			, -1												HomelessnessStatusId					
			, -1												EconomicallyDisadvantagedStatusId		
			, -1												FosterCareStatusId					
			, isnull(rdis.DimImmigrantStatusId, -1)				ImmigrantStatusId
			, -1												PrimaryDisabilityTypeId				
			, -1												SpecialEducationServicesExitDateId	
			, -1												MigrantStudentQualifyingArrivalDateId	
			, -1												LastQualifyingMoveDateId				
		
		FROM Staging.K12Enrollment ske
		JOIN RDS.DimSchoolYears rsy
			ON ske.SchoolYear = rsy.SchoolYear
	-- seas (rds)
		JOIN RDS.DimSeas rds
			ON convert(date, rds.RecordStartDateTime)  <= @SYEndDate
			AND ISNULL(convert(date, rds.RecordEndDateTime), @SYEndDate) >= @SYStartDate
	--dimpeople	(rds) - direct join to DimPeople_Current
		LEFT JOIN RDS.DimPeople_Current rdpc
			ON ske.StudentIdentifierState = rdpc.K12StudentStudentIdentifierState
			AND ISNULL(ske.Birthdate, '1900-01-01') = ISNULL(rdpc.BirthDate, '1900-01-01')
			AND rdpc.IsActiveK12Student = 1
	--age			
		JOIN RDS.DimAges rda
			ON RDS.Get_Age(ske.Birthdate, @MembershipDate) = rda.AgeValue
	-- TitleIII Status
		JOIN Staging.ProgramParticipationTitleIII sppt3
			ON ske.SchoolYear = sppt3.SchoolYear		
			AND ske.StudentIdentifierState = sppt3.StudentIdentifierState
			AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppt3.LeaIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppt3.SchoolIdentifierSea, '')
			AND ISNULL(sppt3.ProgramParticipationStartDate, @SYStartDate) <= @SYEndDate
			AND ISNULL(sppt3.ProgramParticipationExitDate, @SYEndDate) >= @SYStartDate
	--english learner
		JOIN Staging.PersonStatus el 
			ON ske.SchoolYear = el.SchoolYear		
			AND ske.StudentIdentifierState = el.StudentIdentifierState
			AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(el.LeaIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(el.SchoolIdentifierSea, '')
			AND ISNULL(el.EnglishLearner_StatusStartDate, @SYStartDate) <= @SYEndDate
			AND ISNULL(el.EnglishLearner_StatusExitDate, @SYEndDate) >= @SYStartDate
	-- Leas (rds)
		LEFT JOIN RDS.DimLeas rdl
			ON ske.LeaIdentifierSeaAccountability = rdl.LeaIdentifierSea
			AND rdl.RecordStartDateTime <= @SYEndDate
			AND ISNULL(rdl.RecordEndDateTime, @SYEndDate) >= @SYStartDate
	-- K12Schools (rds)
		LEFT JOIN RDS.DimK12Schools rdksch
			ON ske.SchoolIdentifierSea = rdksch.SchoolIdentifierSea
			AND rdksch.RecordStartDateTime  <= @SYEndDate
			AND ISNULL(rdksch.RecordEndDateTime, @SYEndDate) >= @SYStartDate
	--title III (rds)
		LEFT JOIN #vwTitleIIIStatuses rdt3s
			ON ISNULL(CAST(sppt3.TitleIIIImmigrantStatus AS INT), -1) 			= ISNULL(CAST(rdt3s.TitleIIIImmigrantParticipationStatusMap AS SMALLINT), -1)
			AND ISNULL(sppt3.TitleIIILanguageInstructionProgramType, 'MISSING') = ISNULL(rdt3s.TitleIIILanguageInstructionProgramTypeMap, rdt3s.TitleIIILanguageInstructionProgramTypeCode)
			AND ISNULL(sppt3.Proficiency_TitleIII, 'MISSING') 					= ISNULL(rdt3s.ProficiencyStatusMap, rdt3s.ProficiencyStatusCode) 
			AND ISNULL(sppt3.TitleIIIAccountabilityProgressStatus, 'MISSING') 	= ISNULL(rdt3s.TitleIIIAccountabilityProgressStatusMap, rdt3s.TitleIIIAccountabilityProgressStatusCode)
			--AND ISNULL(CAST(sppt3.EnglishLearnerExitedStatus AS INT), -1)   	= ISNULL(CAST(rdt3s.EnglishLearnerExitedStatusMap AS SMALLINT), -1)
			AND rdt3s.ProgramParticipationTitleIIILiepCode 						= 'MISSING'
	--immigrant (rds)
		LEFT JOIN #vwImmigrantStatuses rdis
			ON ISNULL(sppt3.TitleIIIImmigrantStatus, -1) 						= ISNULL(CAST(rdis.TitleIIIImmigrantStatusMap AS SMALLINT), -1)
			AND ISNULL(sppt3.TitleIIIImmigrantParticipationStatus, -1) 			= ISNULL(CAST(rdis.TitleIIIImmigrantParticipationStatusMap AS SMALLINT), -1)
	--english learner (rds)
		LEFT JOIN #vwEnglishLearnerStatuses rdels
			ON ISNULL(CAST(el.EnglishLearnerStatus AS SMALLINT), -1) = ISNULL(CAST(rdels.EnglishLearnerStatusMap AS SMALLINT), -1)
			AND PerkinsEnglishLearnerStatusCode = 'MISSING'
	--languages (rds)
		LEFT JOIN #vwLanguages rdvl
			ON ISNULL(el.ISO_639_2_NativeLanguage, 'MISSING') = ISNULL(rdvl.Iso6392LanguageMap, 'MISSING')
	--grade (rds)
		LEFT JOIN #vwGradeLevels rgls
			ON ske.GradeLevel = rgls.GradeLevelMap
			AND rgls.GradeLevelTypeDescription = 'Entry Grade Level'
	--race (rds)	
		LEFT JOIN #vwUnduplicatedRaceMap spr 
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
		WHERE ske.EnrollmentEntryDate  <= @SYEndDate
		AND ISNULL(ske.EnrollmentExitDate, @SYEndDate) >= @SYStartDate
		AND (@DebugMode = 0 OR (ske.StudentIdentifierState = @StudentIdentifierState AND ske.SchoolYear = @SchoolYear))

		IF @DebugMode = 1
		BEGIN
			SELECT
				@StudentIdentifierState AS StudentIdentifierState
				, ske.Id AS K12EnrollmentStagingId
				, CASE WHEN ske.Id IS NULL THEN 0 ELSE 1 END AS FoundInK12Enrollment
				, CASE WHEN EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = ske.Id) THEN 1 ELSE 0 END AS MadeItIntoFacts
				, CASE
					WHEN ske.Id IS NULL THEN 'Staging.K12Enrollment'
					WHEN NOT EXISTS (SELECT 1 FROM RDS.DimSchoolYears rsy WHERE ske.SchoolYear = rsy.SchoolYear) THEN 'JOIN RDS.DimSchoolYears'
					WHEN NOT EXISTS (
						SELECT 1
						FROM RDS.DimSeas rds
						WHERE CONVERT(DATE, rds.RecordStartDateTime) <= @SYEndDate
							AND ISNULL(CONVERT(DATE, rds.RecordEndDateTime), @SYEndDate) >= @SYStartDate
					) THEN 'JOIN RDS.DimSeas'
					WHEN NOT EXISTS (SELECT 1 FROM RDS.DimAges rda WHERE RDS.Get_Age(ske.Birthdate, @MembershipDate) = rda.AgeValue) THEN 'JOIN RDS.DimAges'
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.ProgramParticipationTitleIII sppt3
						WHERE ske.SchoolYear = sppt3.SchoolYear
							AND ske.StudentIdentifierState = sppt3.StudentIdentifierState
							AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppt3.LeaIdentifierSeaAccountability, '')
							AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppt3.SchoolIdentifierSea, '')
							AND ISNULL(sppt3.ProgramParticipationStartDate, @SYStartDate) <= @SYEndDate
							AND ISNULL(sppt3.ProgramParticipationExitDate, @SYEndDate) >= @SYStartDate
					) THEN 'JOIN Staging.ProgramParticipationTitleIII'
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.PersonStatus el
						WHERE ske.SchoolYear = el.SchoolYear
							AND ske.StudentIdentifierState = el.StudentIdentifierState
							AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(el.LeaIdentifierSeaAccountability, '')
							AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(el.SchoolIdentifierSea, '')
							AND ISNULL(el.EnglishLearner_StatusStartDate, @SYStartDate) <= @SYEndDate
							AND ISNULL(el.EnglishLearner_StatusExitDate, @SYEndDate) >= @SYStartDate
					) THEN 'JOIN Staging.PersonStatus EnglishLearner'
					WHEN ske.EnrollmentEntryDate IS NULL OR ske.EnrollmentEntryDate > @SYEndDate OR ISNULL(ske.EnrollmentExitDate, @SYEndDate) < @SYStartDate THEN 'WHERE EnrollmentEntryDate/EnrollmentExitDate'
					WHEN NOT EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = ske.Id) THEN 'Unknown - all required joins matched but no #Facts row was inserted'
					ELSE 'Inserted into #Facts'
				END AS DebugResult
				, (SELECT COUNT(1) FROM #Facts) AS FactsRowsForStudent
				, CASE WHEN EXISTS (SELECT 1 FROM RDS.DimSchoolYears rsy WHERE ske.SchoolYear = rsy.SchoolYear) THEN 1 ELSE 0 END AS MatchedDimSchoolYears
				, CASE WHEN EXISTS (SELECT 1 FROM RDS.DimSeas rds WHERE CONVERT(DATE, rds.RecordStartDateTime) <= @SYEndDate AND ISNULL(CONVERT(DATE, rds.RecordEndDateTime), @SYEndDate) >= @SYStartDate) THEN 1 ELSE 0 END AS MatchedDimSeas
				, CASE WHEN EXISTS (SELECT 1 FROM RDS.DimAges rda WHERE RDS.Get_Age(ske.Birthdate, @MembershipDate) = rda.AgeValue) THEN 1 ELSE 0 END AS MatchedDimAges
				, CASE WHEN EXISTS (
					SELECT 1
					FROM Staging.ProgramParticipationTitleIII sppt3
					WHERE ske.SchoolYear = sppt3.SchoolYear
						AND ske.StudentIdentifierState = sppt3.StudentIdentifierState
						AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppt3.LeaIdentifierSeaAccountability, '')
						AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppt3.SchoolIdentifierSea, '')
						AND ISNULL(sppt3.ProgramParticipationStartDate, @SYStartDate) <= @SYEndDate
						AND ISNULL(sppt3.ProgramParticipationExitDate, @SYEndDate) >= @SYStartDate
				) THEN 1 ELSE 0 END AS MatchedProgramParticipationTitleIII
				, CASE WHEN EXISTS (
					SELECT 1
					FROM Staging.PersonStatus el
					WHERE ske.SchoolYear = el.SchoolYear
						AND ske.StudentIdentifierState = el.StudentIdentifierState
						AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(el.LeaIdentifierSeaAccountability, '')
						AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(el.SchoolIdentifierSea, '')
						AND ISNULL(el.EnglishLearner_StatusStartDate, @SYStartDate) <= @SYEndDate
						AND ISNULL(el.EnglishLearner_StatusExitDate, @SYEndDate) >= @SYStartDate
				) THEN 1 ELSE 0 END AS MatchedEnglishLearnerPersonStatus
				, CASE WHEN ske.EnrollmentEntryDate IS NOT NULL AND ske.EnrollmentEntryDate <= @SYEndDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate) >= @SYStartDate THEN 1 ELSE 0 END AS PassedEnrollmentDateFilter
			FROM (SELECT @StudentIdentifierState AS StudentIdentifierState) debugStudent
			LEFT JOIN Staging.K12Enrollment ske
				ON ske.StudentIdentifierState = debugStudent.StudentIdentifierState
				AND ske.SchoolYear = @SchoolYear
			ORDER BY ske.Id

			RETURN
		END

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
			, [DisabilityStatusId]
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
			, [DisabilityStatusId]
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