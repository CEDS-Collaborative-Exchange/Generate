/**********************************************************************
Author: AEM Corp
Date:	1/6/2022
Description: Migrates Graduate/Completer Data from Staging to RDS.FactK12StudentCounts

NOTE: This Stored Procedure processes files: 040
************************************************************************/
CREATE PROCEDURE [Staging].[Staging-to-FactK12StudentCounts_GraduatesCompleters]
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

	BEGIN TRY

	-- Drop temp tables.  This allows for running the procedure as a script while debugging
		IF OBJECT_ID(N'tempdb..#vwK12AcademicAwardStatuses') IS NOT NULL DROP TABLE #vwK12AcademicAwardStatuses
		IF OBJECT_ID(N'tempdb..#vwK12Demographics') IS NOT NULL DROP TABLE #vwK12Demographics
		IF OBJECT_ID(N'tempdb..#vwRaces') IS NOT NULL DROP TABLE #vwRaces
		IF OBJECT_ID(N'tempdb..#vwIdeaStatuses') IS NOT NULL DROP TABLE #vwIdeaStatuses
		IF OBJECT_ID(N'tempdb..#vwEconomicallyDisadvantagedStatuses') IS NOT NULL DROP TABLE #vwEconomicallyDisadvantagedStatuses
		IF OBJECT_ID(N'tempdb..#vwHomelessnessStatuses') IS NOT NULL DROP TABLE #vwHomelessnessStatuses
		IF OBJECT_ID(N'tempdb..#vwMigrantStatuses') IS NOT NULL DROP TABLE #vwMigrantStatuses

	--Set the standard variables used throughout
		DECLARE 
		@FactTypeId int,
		@SchoolYearId int,
		@ReportingStartDate date,
		@ReportingEndDate date,
		@SYStartDate date,
		@SYEndDate date

		SELECT @SchoolYearId = DimSchoolYearId 
		FROM RDS.DimSchoolYears
		WHERE SchoolYear = @SchoolYear

		SET @SYStartDate = staging.GetFiscalYearStartDate(@SchoolYear)
		SET @SYEndDate = staging.GetFiscalYearEndDate(@SchoolYear)

		--Set the reporting period as 10-01 to 09-30
		SELECT @ReportingStartDate = CAST(CAST(@SchoolYear - 1 AS CHAR(4)) + '-10-01'AS DATE)
		SELECT @ReportingEndDate = CAST(CAST(@SchoolYear AS CHAR(4)) + '-09-30'AS DATE)

	-- No longer using #dimPeople temp table - direct join to DimPeople_Current

	--Create the temp views (and any relevant indexes) needed for this domain
		SELECT *
		INTO #vwK12AcademicAwardStatuses
		FROM RDS.vwDimK12AcademicAwardStatuses
		WHERE SchoolYear = @SchoolYear
		CREATE CLUSTERED INDEX ix_tempvwK12AcademicAwardStatuses 
			ON #vwK12AcademicAwardStatuses (HighSchoolDiplomaTypeCode);

		SELECT *
		INTO #vwK12Demographics
		FROM RDS.vwDimK12Demographics
		WHERE SchoolYear = @SchoolYear
		--CREATE CLUSTERED INDEX ix_tempvwK12Demographics 
		--	ON #vwK12Demographics (EnglishLearnerStatusMap, EconomicDisadvantageStatusCode, HomelessnessStatusCode, HomelessPrimaryNighttimeResidenceCode, HomelessUnaccompaniedYouthStatusCode, MigrantStatusCode, MilitaryConnectedStudentIndicatorCode);

		SELECT *
		INTO #vwIdeaStatuses
		FROM RDS.vwDimIdeaPartBStatuses
		WHERE SchoolYear = @SchoolYear

		--CREATE CLUSTERED INDEX ix_tempvwIdeaStatuses ON #vwIdeaStatuses (IdeaIndicatorMap, PrimaryDisabilityTypeMap, IdeaEducationalEnvironmentMap);

		SELECT *
		INTO #vwRaces
		FROM RDS.vwDimRaces
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwRaces ON #vwRaces (RaceMap);

		SELECT *
		INTO #vwHomelessnessStatuses
		FROM RDS.vwDimHomelessnessStatuses
		WHERE SchoolYear = @SchoolYear
			AND HomelessPrimaryNighttimeResidenceCode =  'MISSING'
			AND HomelessUnaccompaniedYouthStatusCode = 'MISSING'
			AND HomelessServicedIndicatorCode = 'MISSING'

		SELECT *
		INTO #vwEconomicallyDisadvantagedStatuses
		FROM RDS.vwDimEconomicallyDisadvantagedStatuses
		WHERE SchoolYear = @SchoolYear
			AND EligibilityStatusForSchoolFoodServiceProgramsCode = 'MISSING'
			AND NationalSchoolLunchProgramDirectCertificationIndicatorCode = 'MISSING'

		CREATE CLUSTERED INDEX ix_tempvwEconomicallyDisadvantagedStatuses
			ON #vwEconomicallyDisadvantagedStatuses (EconomicDisadvantageStatusMap) --, EligibilityStatusForSchoolFoodServiceProgramsMap, NationalSchoolLunchProgramDirectCertificationIndicatorMap);


		SELECT *
		INTO #vwMigrantStatuses
		FROM RDS.vwDimMigrantStatuses
		WHERE SchoolYear = @SchoolYear
			AND MigrantEducationProgramEnrollmentTypeCode = 'MISSING' 
			AND ContinuationOfServicesReasonCode = 'MISSING'
			AND MigrantEducationProgramServicesTypeCode = 'MISSING'
			AND MigrantPrioritizedForServicesCode = 'MISSING'
			AND MEPContinuationOfServicesStatusCode = 'MISSING'
			and ConsolidatedMEPFundsStatusCode = 'MISSING'

		CREATE CLUSTERED INDEX ix_tempvwMigrantStatuses
			ON #vwMigrantStatuses (MigrantStatusMap) --, MigrantEducationProgramEnrollmentTypeCode, ContinuationOfServicesReasonCode, MigrantEducationProgramServicesTypeCode, MigrantPrioritizedForServicesCode, MEPContinuationOfServicesStatusCode, ConsolidatedMepFundsStatusCode);

	--Set the correct Fact Type
		SELECT @FactTypeId = DimFactTypeId 
		FROM rds.DimFactTypes
		WHERE FactTypeCode = 'graduatescompleters'  --FactTypeId = 8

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
			, K12AcademicAwardStatusId					int null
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
			ske.id														StagingId								
			, rsy.DimSchoolYearId										SchoolYearId							
			, @FactTypeId												FactTypeId							
			, -1														GradeLevelId							
			, -1														AgeId									
			, ISNULL(rdr.DimRaceId, -1)									RaceId								
			, ISNULL(rdkd.DimK12DemographicId, -1)						K12DemographicId						
			, 1															StudentCount							
			, ISNULL(rds.DimSeaId, -1)									SEAId									
			, -1														IEUId									
			, ISNULL(rdl.DimLeaID, -1)									LEAId									
			, ISNULL(rdksch.DimK12SchoolId, -1)							K12SchoolId							
			, ISNULL(rdpc.DimPersonId, -1)								K12Student_CurrentId						
			, ISNULL(rdis.DimIdeaPartBStatusId, -1)						IdeaPartBStatusId
			, -1														LanguageId							
			, ISNULL(rdms.DimMigrantStatusId, -1)						MigrantStatusId						
			, ISNULL(rdkaas.DimK12AcademicAwardStatusId, -1)			K12AcademicAwardStatusId					
			, -1														TitleIStatusId						
			, -1														TitleIIIStatusId						
			, -1														AttendanceId							
			, -1														CohortStatusId						
			, -1														NOrDStatusId							
			, -1														CTEStatusId							
			, -1														K12EnrollmentStatusId					
			, ISNULL(rdels.DimEnglishLearnerStatusId, -1)				EnglishLearnerStatusId				
			, ISNULL(rdhs.DimHomelessnessStatusId, -1)					HomelessnessStatusId					
			, ISNULL(rdeds.DimEconomicallyDisadvantagedStatusId, -1)	EconomicallyDisadvantagedStatusId		
			, -1														FosterCareStatusId					
			, -1 														ImmigrantStatusId						
			, -1														PrimaryDisabilityTypeId				
			, -1 														SpecialEducationServicesExitDateId	
			, -1														MigrantStudentQualifyingArrivalDateId	
			, -1														LastQualifyingMoveDateId				

		FROM Staging.K12Enrollment ske
		JOIN RDS.DimSchoolYears rsy
			ON ske.SchoolYear = rsy.SchoolYear
	--dimpeople	(rds) - direct join to DimPeople_Current
		LEFT JOIN RDS.DimPeople_Current rdpc
			ON ske.StudentIdentifierState = rdpc.K12StudentStudentIdentifierState
			AND ISNULL(ske.Birthdate, '1900-01-01') = ISNULL(rdpc.BirthDate, '1900-01-01')
			AND rdpc.IsActiveK12Student = 1
		JOIN RDS.DimSeas rds
			ON ((rds.RecordStartDateTime BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (rds.RecordStartDateTime < @ReportingStartDate AND ISNULL(rds.RecordEndDateTime, @SYEndDate) > @ReportingStartDate))
		LEFT JOIN RDS.DimLeas rdl
			ON ske.LEAIdentifierSeaAccountability = rdl.LeaIdentifierSea
			AND ((rdl.RecordStartDateTime BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (rdl.RecordStartDateTime < @ReportingStartDate AND ISNULL(rdl.RecordEndDateTime, @SYEndDate) > @ReportingStartDate))
		LEFT JOIN RDS.DimK12Schools rdksch
			ON ske.SchoolIdentifierSea = rdksch.SchoolIdentifierSea
			AND ((rdksch.RecordStartDateTime BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (rdksch.RecordStartDateTime < @ReportingStartDate AND ISNULL(rdksch.RecordEndDateTime, @SYEndDate) > @ReportingStartDate))
		JOIN RDS.vwDimK12Demographics rdkd
			ON rsy.SchoolYear = rdkd.SchoolYear
			AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
		JOIN #vwK12AcademicAwardStatuses rdkaas
			ON ISNULL(ske.HighSchoolDiplomaType, 'MISSING') = ISNULL(rdkaas.HighSchoolDiplomaTypeCode, rdkaas.HighSchoolDiplomaTypeMap)
	--disability
		LEFT JOIN Staging.ProgramParticipationSpecialEducation sppse
			ON ske.SchoolYear = sppse.SchoolYear
			AND ske.StudentIdentifierState = sppse.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability, '') = ISNULL(sppse.LEAIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppse.SchoolIdentifierSea, '')
			AND ((sppse.ProgramParticipationStartDate BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (sppse.ProgramParticipationStartDate < @ReportingStartDate AND ISNULL(sppse.ProgramParticipationEndDate, @SYEndDate) > @ReportingStartDate))
	--race
		LEFT JOIN RDS.vwUnduplicatedRaceMap spr
			ON ske.SchoolYear = spr.SchoolYear
			AND ske.StudentIdentifierState = spr.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability, '') = ISNULL(spr.LeaIdentifierSeaAccountability, '')
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(spr.SchoolIdentifierSea, '')
	--english learner
		LEFT JOIN Staging.PersonStatus el 
			ON ske.SchoolYear = el.SchoolYear
			AND ske.StudentIdentifierState = el.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability, '') = ISNULL(el.LEAIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(el.SchoolIdentifierSea, '')
			AND el.EnglishLearnerStatus = 1
			AND ((el.EnglishLearner_StatusStartDate BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (el.EnglishLearner_StatusStartDate < @ReportingStartDate AND ISNULL(el.EnglishLearner_StatusExitDate, @SYEndDate) > @ReportingStartDate))
	--homelessness
		LEFT JOIN Staging.PersonStatus homeless 
			ON ske.SchoolYear = homeless.SchoolYear
			AND ske.StudentIdentifierState = homeless.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability, '') = ISNULL(homeless.LEAIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(homeless.SchoolIdentifierSea, '')
			AND homeless.HomelessnessStatus = 1
			AND ((homeless.Homelessness_StatusStartDate BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (homeless.Homelessness_StatusStartDate < @ReportingStartDate AND ISNULL(homeless.Homelessness_StatusExitDate, @SYEndDate) > @ReportingStartDate))
	--economically disadvantaged
		LEFT JOIN Staging.PersonStatus ecoDis
			ON ske.SchoolYear = ecoDis.SchoolYear
			AND ske.StudentIdentifierState = ecoDis.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability, '') = ISNULL(ecoDis.LEAIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(ecoDis.SchoolIdentifierSea, '')
			AND ecoDis.EconomicDisadvantageStatus = 1
			AND ((ecoDis.EconomicDisadvantage_StatusStartDate BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (ecoDis.EconomicDisadvantage_StatusStartDate < @ReportingStartDate AND ISNULL(ecoDis.EconomicDisadvantage_StatusExitDate, @SYEndDate) > @ReportingStartDate))
	--migrant
		LEFT JOIN Staging.PersonStatus migrant
			ON ske.SchoolYear = migrant.SchoolYear
			AND ske.StudentIdentifierState = migrant.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability, '') = ISNULL(migrant.LEAIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(migrant.SchoolIdentifierSea, '')
			AND migrant.MigrantStatus = 1
			AND ((migrant.Migrant_StatusStartDate BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (migrant.Migrant_StatusStartDate < @ReportingStartDate AND ISNULL(migrant.Migrant_StatusExitDate, @SYEndDate) > @ReportingStartDate))
	--english learner (RDS)
		LEFT JOIN RDS.vwDimEnglishLearnerStatuses rdels
			ON rsy.SchoolYear = rdels.SchoolYear
			AND ISNULL(CAST(el.EnglishLearnerStatus AS SMALLINT), -1) = ISNULL(rdels.EnglishLearnerStatusMap, -1)
			AND PerkinsEnglishLearnerStatusCode = 'MISSING'
	--disability status (RDS)
		LEFT JOIN #vwIdeaStatuses rdis
			ON rdis.IdeaIndicatorCode = 'Yes'
			AND rdis.SpecialEducationExitReasonCode = 'MISSING'
			AND rdis.[IdeaEducationalEnvironmentForSchoolAgeCode] = 'MISSING'
			AND rdis.[IdeaEducationalEnvironmentForEarlyChildhoodCode] = 'MISSING'
	--homelessness (RDS)
		LEFT JOIN #vwHomelessnessStatuses rdhs
			ON ISNULL(CAST(homeless.HomelessnessStatus AS SMALLINT), -1) = ISNULL(CAST(rdhs.HomelessnessStatusMap AS SMALLINT), -1)
			AND rdhs.HomelessPrimaryNighttimeResidenceCode = 'MISSING'
			AND rdhs.HomelessUnaccompaniedYouthStatusCode = 'MISSING'
	--economically disadvantaged (RDS)
		LEFT JOIN #vwEconomicallyDisadvantagedStatuses rdeds
			ON ISNULL(CAST(ecoDis.EconomicDisadvantageStatus AS SMALLINT), -1) = ISNULL(rdeds.EconomicDisadvantageStatusMap, -1)
			AND rdeds.EligibilityStatusForSchoolFoodServiceProgramsCode = 'MISSING'
			AND rdeds.NationalSchoolLunchProgramDirectCertificationIndicatorCode = 'MISSING'
	--migrant (RDS)
		LEFT JOIN #vwMigrantStatuses rdms
			ON ISNULL(CAST(migrant.MigrantStatus AS SMALLINT), -1) = ISNULL(CAST(rdms.MigrantStatusMap AS SMALLINT), -1)
	--race (RDS)
		LEFT JOIN #vwRaces rdr
			ON ISNULL(rdr.RaceMap, rdr.RaceCode) =
				CASE
					when ske.HispanicLatinoEthnicity = 1 then 'HispanicorLatinoEthnicity'
					WHEN spr.RaceMap IS NOT NULL THEN spr.RaceMap
					ELSE 'Missing'
				END
				AND rsy.SchoolYear = rdr.SchoolYear
		WHERE ((ske.EnrollmentEntryDate BETWEEN @ReportingStartDate and @ReportingEndDate)
				OR (ske.EnrollmentEntryDate < @ReportingStartDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate) > @ReportingStartDate))
		AND ISNULL(ske.HighSchoolDiplomaType, '') <> ''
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
						WHERE (rds.RecordStartDateTime BETWEEN @ReportingStartDate and @ReportingEndDate)
							OR (rds.RecordStartDateTime < @ReportingStartDate AND ISNULL(rds.RecordEndDateTime, @SYEndDate) > @ReportingStartDate)
					) THEN 'JOIN RDS.DimSeas'
					WHEN NOT EXISTS (
						SELECT 1
						FROM RDS.vwDimK12Demographics rdkd
						WHERE ske.SchoolYear = rdkd.SchoolYear
							AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
					) THEN 'JOIN RDS.vwDimK12Demographics'
					WHEN NOT EXISTS (
						SELECT 1
						FROM #vwK12AcademicAwardStatuses rdkaas
						WHERE ISNULL(ske.HighSchoolDiplomaType, 'MISSING') = ISNULL(rdkaas.HighSchoolDiplomaTypeCode, rdkaas.HighSchoolDiplomaTypeMap)
					) THEN 'JOIN RDS.vwDimK12AcademicAwardStatuses'
					WHEN NOT (((ske.EnrollmentEntryDate BETWEEN @ReportingStartDate and @ReportingEndDate)
						OR (ske.EnrollmentEntryDate < @ReportingStartDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate) > @ReportingStartDate))) THEN 'WHERE EnrollmentEntryDate/EnrollmentExitDate'
					WHEN ISNULL(ske.HighSchoolDiplomaType, '') = '' THEN 'WHERE HighSchoolDiplomaType'
					WHEN NOT EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = ske.Id) THEN 'Unknown - all required joins matched but no #Facts row was inserted'
					ELSE 'Inserted into #Facts'
				END AS DebugResult
				, (SELECT COUNT(1) FROM #Facts) AS FactsRowsForStudent
				, CASE WHEN EXISTS (SELECT 1 FROM RDS.DimSchoolYears rsy WHERE ske.SchoolYear = rsy.SchoolYear) THEN 1 ELSE 0 END AS MatchedDimSchoolYears
				, CASE WHEN EXISTS (
					SELECT 1
					FROM RDS.DimSeas rds
					WHERE (rds.RecordStartDateTime BETWEEN @ReportingStartDate and @ReportingEndDate)
						OR (rds.RecordStartDateTime < @ReportingStartDate AND ISNULL(rds.RecordEndDateTime, @SYEndDate) > @ReportingStartDate)
				) THEN 1 ELSE 0 END AS MatchedDimSeas
				, CASE WHEN EXISTS (
					SELECT 1
					FROM RDS.vwDimK12Demographics rdkd
					WHERE ske.SchoolYear = rdkd.SchoolYear
						AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
				) THEN 1 ELSE 0 END AS MatchedDimK12Demographics
				, CASE WHEN EXISTS (
					SELECT 1
					FROM #vwK12AcademicAwardStatuses rdkaas
					WHERE ISNULL(ske.HighSchoolDiplomaType, 'MISSING') = ISNULL(rdkaas.HighSchoolDiplomaTypeCode, rdkaas.HighSchoolDiplomaTypeMap)
				) THEN 1 ELSE 0 END AS MatchedK12AcademicAwardStatuses
				, CASE WHEN ((ske.EnrollmentEntryDate BETWEEN @ReportingStartDate and @ReportingEndDate)
					OR (ske.EnrollmentEntryDate < @ReportingStartDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate) > @ReportingStartDate)) THEN 1 ELSE 0 END AS PassedEnrollmentReportingPeriodFilter
				, CASE WHEN ISNULL(ske.HighSchoolDiplomaType, '') <> '' THEN 1 ELSE 0 END AS PassedHighSchoolDiplomaTypeFilter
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
			, [LanguageId]
			, [MigrantStatusId]
			, [K12AcademicAwardStatusId]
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
			, [K12AcademicAwardStatusId]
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

	END TRY
	BEGIN CATCH
			insert into app.DataMigrationHistories
		(DataMigrationHistoryDate, DataMigrationTypeId, DataMigrationHistoryMessage) 
		values	(getutcdate(), 2, 'ERROR: ' + ERROR_MESSAGE())
	END CATCH
		
END
