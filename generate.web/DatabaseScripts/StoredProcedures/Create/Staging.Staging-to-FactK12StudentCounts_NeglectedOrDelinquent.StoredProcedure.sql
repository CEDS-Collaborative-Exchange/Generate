/**********************************************************************
Author: AEM Corp
Date:	2/20/2023
Description: Migrates Neglected Or Delinquent Data from Staging to RDS.FactK12StudentCounts

NOTE: This Stored Procedure processes files: 
FS119 
	1. Neglected programs participation table - state agency	869	The number of students participating in NEGLECTED programs 
		under Title I, Part D, Subpart 1 (State Agency) of ESEA as amended.
	2. Delinquent programs participation table - state agency	870	The number of students participating in DELINQUENT programs 
		under Title I, Part D, Subpart 1 (State Agency) of ESEA as amended.

FS127
	1. Delinquent programs participation table - LEA	872	The number of students participating in programs for DELINQUENT students 
		under Title I, Part D, Subpart 2 (LEA) of ESEA, as amended.
	2. At-Risk programs participation table - LEA	873	The number of students participating in programs for AT-RISK students 
		under Title I, Part D, Subpart 2 (LEA) of ESEA, as amended.

FS180 - Retired?

FS181 - Retired?

FS218
	1. The number of students participating in NEGLECTED AND DELINQUENT programs under Title I, Part D, Subpart 1 (State Agency) of ESEA, as amended, 
		who attained academic and career and technical outcomes while enrolled in the programs.

FS219
	1. The number of students participating in AT-RISK AND DELINQUENT programs under Title I, Part D, Subpart 2 (LEA) of ESEA, as amended, 
		who attained academic and career and technical outcomes while enrolled in the programs.
FS220
	1. The number of students participating in NEGLECTED AND DELINQUENT programs under Title I, Part D, Subpart 1 (State Agency) of ESEA, as amended, 
		who attained academic and career and technical outcomes up to 90 calendar days after exiting the program.

FS221
	1. The number of students participating in AT-RISK AND DELINQUENT programs under Title I, Part D, Subpart 2 (LEA) of ESEA, as amended, 
		who attained academic and career and technical outcomes up to 90 calendar days after exiting the program.

************************************************************************/
CREATE PROCEDURE [Staging].[Staging-to-FactK12StudentCounts_NeglectedOrDelinquent]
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
	IF OBJECT_ID(N'tempdb..#vwRaces') IS NOT NULL DROP TABLE #vwRaces
	IF OBJECT_ID(N'tempdb..#vwGradeLevels') IS NOT NULL DROP TABLE #vwGradeLevels
	IF OBJECT_ID(N'tempdb..#vwNorDStatuses') IS NOT NULL DROP TABLE #vwNorDStatuses

	BEGIN TRY

		DECLARE 
		@FactTypeId INT,
		@SchoolYearId INT,
		@SYStartDate DATE,
		@SYEndDate DATE
		
		SELECT @SchoolYearId = DimSchoolYearId 
		FROM RDS.DimSchoolYears
		WHERE SchoolYear = @SchoolYear

		SET @SYStartDate = staging.GetFiscalYearStartDate(@SchoolYear)
		SET @SYEndDate = staging.GetFiscalYearEndDate(@SchoolYear)

	-- No longer using #dimPeople temp table - direct join to DimPeople_Current

	--Create the temp views (and any relevant indexes) needed for this domain
		SELECT *
		INTO #vwGradeLevels
		FROM RDS.vwDimGradeLevels
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwGradeLevels 
			ON #vwGradeLevels (GradeLevelTypeDescription, GradeLevelMap);

		SELECT *
		INTO #vwRaces
		FROM RDS.vwDimRaces
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwRaces 
			ON #vwRaces (RaceMap);

		SELECT *
		INTO #vwNorDStatuses
		FROM RDS.vwDimNOrDStatuses
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwNorDStatuses 
			ON #vwNorDStatuses (
				NeglectedOrDelinquentLongTermStatusCode,
				NeglectedProgramTypeCode,
				DelinquentProgramTypeCode,
				NeglectedOrDelinquentProgramTypeCode,
				NeglectedOrDelinquentAcademicAchievementIndicatorMap,
				NeglectedOrDelinquentAcademicOutcomeIndicatorMap
			);

		SELECT *
		INTO #vwCteOutcomeIndicators
		FROM RDS.vwDimCteOutcomeIndicators
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwCteOutcomeIndicators
			ON #vwCteOutcomeIndicators (DimCteOutcomeIndicatorId);

		--Set the correct Fact Type
		SELECT @FactTypeId = DimFactTypeId 
		FROM rds.DimFactTypes
		WHERE FactTypeCode = 'neglectedordelinquent'	--DimFactTypeId = 15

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
			, StatusStartDateNeglectedOrDelinquentId	int null
			, StatusExitDateNeglectedOrDelinquentId		int null
			, CTEOutcomeIndicatorId						int null
		)

		INSERT INTO #Facts
		SELECT DISTINCT
			ske.id														StagingId								
			, rsy.DimSchoolYearId										SchoolYearId							
			, @FactTypeId												FactTypeId							
			, ISNULL(rgls.DimGradeLevelId, -1)							GradeLevelId							
			, -1 														AgeId									
			, ISNULL(rdr.DimRaceId, -1)									RaceId								
			, -1														K12DemographicId						
			, 1															StudentCount							
			, ISNULL(rds.DimSeaId, -1)									SEAId									
			, -1														IEUId									
			, ISNULL(rdl.DimLeaID, -1)									LEAId									
			, ISNULL(rdksch.DimK12SchoolId, -1)							K12SchoolId							
			, ISNULL(rdpc.DimPersonId, -1)								K12Student_CurrentId							
			, ISNULL(rdis.DimIdeaPartBStatusId, -1)						IdeaPartBStatusId
			, -1														DisabilityStatusId							
			, -1														LanguageId							
			, -1								 						MigrantStatusId						
			, -1														TitleIStatusId						
			, -1														TitleIIIStatusId						
			, -1														AttendanceId							
			, -1 														CohortStatusId						
			, ISNULL(rdnds.DimNOrDStatusId, -1)							NOrDStatusId							
			, -1														CTEStatusId							
			, -1														K12EnrollmentStatusId					
			, ISNULL(rdels.DimEnglishLearnerStatusId, -1)				EnglishLearnerStatusId				
			, -1														HomelessnessStatusId					
			, -1														EconomicallyDisadvantagedStatusId		
			, -1														FosterCareStatusId					
			, -1														ImmigrantStatusId						
			, -1														PrimaryDisabilityTypeId				
			, -1														SpecialEducationServicesExitDateId	
			, -1														MigrantStudentQualifyingArrivalDateId	
			, -1														LastQualifyingMoveDateId	
			, ISNULL(rds.Get_DimDate(sppnord.ProgramParticipationStartDate), -1)	StatusStartDateNeglectedOrDelinquentId
			, ISNULL(rds.Get_DimDate(sppnord.ProgramParticipationExitDate), -1)		StatusExitDateNeglectedOrDelinquentId
			, ISNULL(rdcoi.DimCteOutcomeIndicatorId, -1)				CTEOutcomeIndicatorId

		FROM Staging.K12Enrollment ske
		JOIN Staging.K12Organization sko
			on isnull(ske.LeaIdentifierSeaAccountability,'') = isnull(sko.LeaIdentifierSea,'')
			and isnull(ske.SchoolIdentifierSea,'') = isnull(sko.SchoolIdentifierSea,'')
			and LEA_IsReportedFederally = 1
		JOIN RDS.DimSchoolYears rsy
			ON ske.SchoolYear = rsy.SchoolYear
			and ske.SchoolYear = @SchoolYear
		JOIN RDS.DimSeas rds
			ON ske.EnrollmentEntryDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)
	--dimpeople	(rds) - direct join to DimPeople_Current
		LEFT JOIN RDS.DimPeople_Current rdpc
			ON ske.StudentIdentifierState = rdpc.K12StudentStudentIdentifierState
			AND ISNULL(ske.Birthdate, '1900-01-01') = ISNULL(rdpc.BirthDate, '1900-01-01')
			AND rdpc.IsActiveK12Student = 1
		LEFT JOIN RDS.DimLeas rdl
			ON ske.LeaIdentifierSeaAccountability = rdl.LeaIdentifierSea
			AND ske.EnrollmentEntryDate BETWEEN rdl.RecordStartDateTime AND ISNULL(rdl.RecordEndDateTime, @SYEndDate)
		LEFT JOIN RDS.DimK12Schools rdksch
			ON ske.SchoolIdentifierSea = rdksch.SchoolIdentifierSea
			AND ske.EnrollmentEntryDate BETWEEN rdksch.RecordStartDateTime AND ISNULL(rdksch.RecordEndDateTime, @SYEndDate)
	--negelected or delinquent
		LEFT JOIN Staging.ProgramParticipationNOrD sppnord
			ON ske.SchoolYear = sppnord.SchoolYear		
			AND ske.StudentIdentifierState = sppnord.StudentIdentifierState
			AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppnord.LeaIdentifierSeaAccountability, '')
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppnord.SchoolIdentifierSea, '')
			AND sppnord.ProgramParticipationStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
	--idea disability status
		LEFT JOIN Staging.ProgramParticipationSpecialEducation idea
			ON ske.SchoolYear = idea.SchoolYear		
			AND ske.StudentIdentifierState = idea.StudentIdentifierState
			AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(idea.LeaIdentifierSeaAccountability, '')
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(idea.SchoolIdentifierSea, '')
			AND sppnord.ProgramParticipationStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
	--english learner
		LEFT JOIN Staging.PersonStatus el 
			ON ske.SchoolYear = el.SchoolYear		
			AND ske.StudentIdentifierState = el.StudentIdentifierState
			AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(el.LeaIdentifierSeaAccountability, '') 
			AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(el.SchoolIdentifierSea, '')
			AND el.EnglishLearner_StatusStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
	--race	
		LEFT JOIN RDS.vwUnduplicatedRaceMap spr 
			ON spr.SchoolYear = @SchoolYear
			AND ske.StudentIdentifierState = spr.StudentIdentifierState
			AND ISNULL(ske.LEAIdentifierSeaAccountability,'') = ISNULL(spr.LeaIdentifierSeaAccountability,'')
			AND ISNULL(ske.SchoolIdentifierSea,'') = ISNULL(spr.SchoolIdentifierSea,'')
	--neglected or delinquent (RDS)
		LEFT JOIN #vwNorDStatuses rdnds
			ON rdnds.SchoolYear = @SchoolYear
			AND ISNULL(CAST(sppnord.NeglectedOrDelinquentStatus AS SMALLINT), -1) = ISNULL(rdnds.NeglectedOrDelinquentStatusMap, -1)
			AND ISNULL(CAST(sppnord.NeglectedOrDelinquentLongTermStatus AS SMALLINT), -1) = ISNULL(rdnds.NeglectedOrDelinquentLongTermStatusMap, -1)
			AND ISNULL(sppnord.NeglectedOrDelinquentProgramType, 'MISSING') = ISNULL(rdnds.NeglectedOrDelinquentProgramTypeMap, rdnds.NeglectedOrDelinquentProgramTypeCode)
			AND ISNULL(sppnord.NeglectedProgramType, 'MISSING') = ISNULL(rdnds.NeglectedProgramTypeMap, rdnds.NeglectedProgramTypeCode)
			AND ISNULL(sppnord.DelinquentProgramType, 'MISSING') = ISNULL(rdnds.DelinquentProgramTypeMap, rdnds.DelinquentProgramTypeCode)
			AND ISNULL(sppnord.NeglectedOrDelinquentProgramEnrollmentSubpart, 'MISSING') = ISNULL(rdnds.NeglectedOrDelinquentProgramEnrollmentSubpartMap, rdnds.NeglectedOrDelinquentProgramEnrollmentSubpartCode)
			AND ISNULL(CAST(sppnord.NeglectedOrDelinquentAcademicAchievementIndicator AS SMALLINT), -1) = ISNULL(rdnds.NeglectedOrDelinquentAcademicAchievementIndicatorMap, -1)
			AND ISNULL(CAST(sppnord.NeglectedOrDelinquentAcademicOutcomeIndicator AS SMALLINT), -1) = ISNULL(rdnds.NeglectedOrDelinquentAcademicOutcomeIndicatorMap, -1)
	--cte outcome indicators (RDS)
		LEFT JOIN RDS.vwDimCteOutcomeIndicators rdcoi
			ON rdcoi.SchoolYear = @SchoolYear
			AND ISNULL(sppnord.EdFactsAcademicOrCareerAndTechnicalOutcomeType, 'MISSING') = ISNULL(rdcoi.EdFactsAcademicOrCareerAndTechnicalOutcomeTypeMap, rdcoi.EdFactsAcademicOrCareerAndTechnicalOutcomeTypeCode)
			AND ISNULL(sppnord.EdFactsAcademicOrCareerAndTechnicalOutcomeExitType, 'MISSING') = ISNULL(rdcoi.EdFactsAcademicOrCareerAndTechnicalOutcomeExitTypeMap, rdcoi.EdFactsAcademicOrCareerAndTechnicalOutcomeExitTypeCode)
			AND ISNULL(rdcoi.PerkinsPostProgramPlacementIndicatorCode, 'MISSING') = 'MISSING'
	--idea disability (RDS)
		LEFT JOIN RDS.vwDimIdeaPartBStatuses rdis
			ON rdis.SchoolYear = @SchoolYear
			AND ISNULL(CAST(idea.IDEAIndicator AS SMALLINT), -1) = ISNULL(rdis.IdeaIndicatorMap, -1)
			AND rdis.IdeaEducationalEnvironmentForSchoolAgeCode = 'MISSING'
			AND rdis.IdeaEducationalEnvironmentForEarlyChildhoodCode = 'MISSING'
			AND rdis.SpecialEducationExitReasonCode = 'MISSING'
	--english learner (RDS)
		LEFT JOIN RDS.vwDimEnglishLearnerStatuses rdels
			ON rdels.SchoolYear = @SchoolYear
			AND ISNULL(CAST(el.EnglishLearnerStatus AS SMALLINT), -1) = ISNULL(rdels.EnglishLearnerStatusMap, -1)
			AND PerkinsEnglishLearnerStatusCode = 'MISSING'
	--grade (RDS)
		LEFT JOIN #vwGradeLevels rgls
			ON ske.GradeLevel = rgls.GradeLevelMap
			AND rgls.GradeLevelTypeDescription = 'Entry Grade Level'
	--race (RDS)	
		LEFT JOIN #vwRaces rdr
			ON ISNULL(rdr.RaceMap, rdr.RaceCode) =
				CASE
					when ske.HispanicLatinoEthnicity = 1 then 'HispanicorLatinoEthnicity'
					WHEN spr.RaceMap IS NOT NULL THEN spr.RaceMap
					ELSE 'Missing'
				END
	--Lea Operational Status	
		LEFT JOIN Staging.SourceSystemReferenceData sssrd
			ON sko.SchoolYear = sssrd.SchoolYear
			AND sko.LEA_OperationalStatus = sssrd.InputCode
			AND sssrd.Tablename = 'RefOperationalStatus'
			AND sssrd.TableFilter = '000174'
		WHERE sppnord.NeglectedOrDelinquentProgramEnrollmentSubpart is not NULL
			AND sppnord.NeglectedOrDelinquentStatus = 1 -- Only get NorD students
			AND sssrd.OutputCode not in ('Closed', 'FutureAgency', 'Inactive', 'MISSING')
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
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.K12Organization sko
						WHERE isnull(ske.LeaIdentifierSeaAccountability,'') = isnull(sko.LeaIdentifierSea,'')
							and isnull(ske.SchoolIdentifierSea,'') = isnull(sko.SchoolIdentifierSea,'')
							and LEA_IsReportedFederally = 1
					) THEN 'JOIN Staging.K12Organization'
					WHEN NOT EXISTS (SELECT 1 FROM RDS.DimSchoolYears rsy WHERE ske.SchoolYear = rsy.SchoolYear and ske.SchoolYear = @SchoolYear) THEN 'JOIN RDS.DimSchoolYears'
					WHEN ske.EnrollmentEntryDate IS NULL OR NOT EXISTS (SELECT 1 FROM RDS.DimSeas rds WHERE ske.EnrollmentEntryDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)) THEN 'JOIN RDS.DimSeas'
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.ProgramParticipationNOrD sppnord
						WHERE ske.SchoolYear = sppnord.SchoolYear
							AND ske.StudentIdentifierState = sppnord.StudentIdentifierState
							AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppnord.LeaIdentifierSeaAccountability, '')
							AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppnord.SchoolIdentifierSea, '')
							AND sppnord.ProgramParticipationStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
							AND sppnord.NeglectedOrDelinquentProgramEnrollmentSubpart is not NULL
							AND sppnord.NeglectedOrDelinquentStatus = 1
					) THEN 'WHERE Staging.ProgramParticipationNOrD'
					WHEN NOT EXISTS (
						SELECT 1
						FROM Staging.K12Organization sko
						JOIN Staging.SourceSystemReferenceData sssrd
							ON sko.SchoolYear = sssrd.SchoolYear
							AND sko.LEA_OperationalStatus = sssrd.InputCode
							AND sssrd.Tablename = 'RefOperationalStatus'
							AND sssrd.TableFilter = '000174'
						WHERE isnull(ske.LeaIdentifierSeaAccountability,'') = isnull(sko.LeaIdentifierSea,'')
							and isnull(ske.SchoolIdentifierSea,'') = isnull(sko.SchoolIdentifierSea,'')
							and LEA_IsReportedFederally = 1
							AND sssrd.OutputCode not in ('Closed', 'FutureAgency', 'Inactive', 'MISSING')
					) THEN 'WHERE LEA OperationalStatus'
					WHEN NOT EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = ske.Id) THEN 'Unknown - all required joins matched but no #Facts row was inserted'
					ELSE 'Inserted into #Facts'
				END AS DebugResult
				, (SELECT COUNT(1) FROM #Facts) AS FactsRowsForStudent
				, CASE WHEN EXISTS (SELECT 1 FROM Staging.K12Organization sko WHERE isnull(ske.LeaIdentifierSeaAccountability,'') = isnull(sko.LeaIdentifierSea,'') and isnull(ske.SchoolIdentifierSea,'') = isnull(sko.SchoolIdentifierSea,'') and LEA_IsReportedFederally = 1) THEN 1 ELSE 0 END AS MatchedK12Organization
				, CASE WHEN EXISTS (SELECT 1 FROM RDS.DimSchoolYears rsy WHERE ske.SchoolYear = rsy.SchoolYear and ske.SchoolYear = @SchoolYear) THEN 1 ELSE 0 END AS MatchedDimSchoolYears
				, CASE WHEN ske.EnrollmentEntryDate IS NOT NULL AND EXISTS (SELECT 1 FROM RDS.DimSeas rds WHERE ske.EnrollmentEntryDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)) THEN 1 ELSE 0 END AS MatchedDimSeas
				, CASE WHEN EXISTS (
					SELECT 1
					FROM Staging.ProgramParticipationNOrD sppnord
					WHERE ske.SchoolYear = sppnord.SchoolYear
						AND ske.StudentIdentifierState = sppnord.StudentIdentifierState
						AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(sppnord.LeaIdentifierSeaAccountability, '')
						AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(sppnord.SchoolIdentifierSea, '')
						AND sppnord.ProgramParticipationStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
						AND sppnord.NeglectedOrDelinquentProgramEnrollmentSubpart is not NULL
						AND sppnord.NeglectedOrDelinquentStatus = 1
				) THEN 1 ELSE 0 END AS PassedNorDProgramFilter
				, CASE WHEN EXISTS (
					SELECT 1
					FROM Staging.K12Organization sko
					JOIN Staging.SourceSystemReferenceData sssrd
						ON sko.SchoolYear = sssrd.SchoolYear
						AND sko.LEA_OperationalStatus = sssrd.InputCode
						AND sssrd.Tablename = 'RefOperationalStatus'
						AND sssrd.TableFilter = '000174'
					WHERE isnull(ske.LeaIdentifierSeaAccountability,'') = isnull(sko.LeaIdentifierSea,'')
						and isnull(ske.SchoolIdentifierSea,'') = isnull(sko.SchoolIdentifierSea,'')
						and LEA_IsReportedFederally = 1
						AND sssrd.OutputCode not in ('Closed', 'FutureAgency', 'Inactive', 'MISSING')
				) THEN 1 ELSE 0 END AS PassedLeaOperationalStatusFilter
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
			, [StatusStartDateNeglectedOrDelinquentId]
			, [StatusExitDateNeglectedOrDelinquentId]
			, [CTEOutcomeIndicatorId]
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
			, [StatusStartDateNeglectedOrDelinquentId]
			, [StatusExitDateNeglectedOrDelinquentId]
			, [CTEOutcomeIndicatorId]
		FROM #Facts

		ALTER INDEX ALL ON RDS.FactK12StudentCounts REBUILD

	END TRY
	BEGIN CATCH
		INSERT INTO app.DataMigrationHistories
			(DataMigrationHistoryDate, DataMigrationTypeId, DataMigrationHistoryMessage) 
			values	(getutcdate(), 2, 'ERROR: ' + ERROR_MESSAGE())
	END CATCH

END
