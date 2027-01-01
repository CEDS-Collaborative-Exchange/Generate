--/**********************************************************************
--Author: AEM Corp
--Date:  5/1/2022
--Description: Migrates Discipline Data from Staging to RDS.FactK12StudentDisciplines

--NOTE: This Stored Procedure processes files: 005, 006, 007, 086, 088, 143, 144

-- CIID-6435 1/12/2024

--************************************************************************/
CREATE PROCEDURE  [Staging].[Staging-to-FactK12StudentDisciplines] 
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
		IF OBJECT_ID(N'tempdb..#vwGradeLevels') IS NOT NULL DROP TABLE #vwGradeLevels
		IF OBJECT_ID(N'tempdb..#vwRaces') IS NOT NULL DROP TABLE #vwRaces
		IF OBJECT_ID(N'tempdb..#vwIdeaStatuses') IS NOT NULL DROP TABLE #vwIdeaStatuses
		IF OBJECT_ID(N'tempdb..#vwUnduplicatedRaceMap') IS NOT NULL DROP TABLE #vwUnduplicatedRaceMap
		IF OBJECT_ID(N'tempdb..#vwEnglishLearnerStatuses') IS NOT NULL DROP TABLE #vwEnglishLearnerStatuses                             
		IF OBJECT_ID(N'tempdb..#vwDisciplineStatuses') IS NOT NULL DROP TABLE #vwDisciplineStatuses
		IF OBJECT_ID(N'tempdb..#tempELStatus') IS NOT NULL DROP TABLE #tempELStatus
		IF OBJECT_ID(N'tempdb..#tempIdeaStatus') IS NOT NULL DROP TABLE #tempIdeaStatus
		IF OBJECT_ID(N'tempdb..#tempIdeaDisability') IS NOT NULL DROP TABLE #tempIdeaDisability
		IF OBJECT_ID(N'tempdb..#Facts') IS NOT NULL DROP TABLE #Facts
               
	BEGIN TRY

		DECLARE 
		@FactTypeId INT,
		@SchoolYearId INT,
		@ChildCountDate DATE,
		@SYStartDate DATE,
		@SYEndDate DATE
		
	--Setting variables to be used in the select statements 
		SELECT @SchoolYearId = DimSchoolYearId 
		FROM RDS.DimSchoolYears
		WHERE SchoolYear = @SchoolYear

		SET @SYStartDate = staging.GetFiscalYearStartDate(@SchoolYear)
		SET @SYEndDate = staging.GetFiscalYearEndDate(@SchoolYear)
		
		DECLARE @DimSeaId int
		SELECT @DimSeaId = (
		SELECT TOP 1 DimSeaId FROM rds.DimSeas 
		WHERE RecordStartDateTime between @SYStartDate and @SYEndDate
		ORDER BY RecordStartDateTime)

	--Set the Child Count date
		SELECT @ChildCountDate = tr.ResponseValue
		FROM App.ToggleQuestions tq
		JOIN App.ToggleResponses tr ON tq.ToggleQuestionId = tr.ToggleQuestionId
		WHERE tq.EmapsQuestionAbbrv = 'CHDCTDTE'

		SELECT @ChildCountDate = CAST(CAST(@SchoolYear - 1 AS CHAR(4)) + '-' + CAST(MONTH(@ChildCountDate) AS VARCHAR(2)) + '-' + CAST(DAY(@ChildCountDate) AS VARCHAR(2)) AS DATE)
	
	-- No longer using #dimPeople temp table - direct join to DimPeople_Current

	-- Creating temp tables to be used in the select statement joins 
		SELECT *
		INTO #vwGradeLevels
		FROM RDS.vwDimGradeLevels
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwGradeLevels 
			ON #vwGradeLevels (GradeLevelTypeDescription, GradeLevelMap);
		
		SELECT *
		INTO #vwIdeaStatuses
		FROM RDS.vwDimIdeaPartBStatuses
		WHERE SchoolYear = @SchoolYear

		--1/12/2024
		CREATE CLUSTERED INDEX ix_tempvwIdeaStatuses 
			ON #vwIdeaStatuses (IdeaIndicatorMap, SpecialEducationExitReasonCode, IdeaEducationalEnvironmentForEarlyChildhoodMap, IdeaEducationalEnvironmentForSchoolageMap);

		SELECT * 
		INTO #vwRaces 
		FROM RDS.vwDimRaces
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwRaces 
			ON #vwRaces (RaceMap);

		SELECT * 
		INTO #vwEnglishLearnerStatuses 
		FROM RDS.vwDimEnglishLearnerStatuses
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwEnglishLearnerStatuses 
			ON #vwEnglishLearnerStatuses (EnglishLearnerStatusMap)

		SELECT * 
		INTO #vwUnduplicatedRaceMap 
		FROM RDS.vwUnduplicatedRaceMap
		WHERE SchoolYear = @SchoolYear

		CREATE CLUSTERED INDEX ix_tempvwUnduplicatedRaceMap 
			ON #vwUnduplicatedRaceMap (StudentIdentifierState, LeaIdentifierSeaAccountability, SchoolIdentifierSea, RaceMap);

		SELECT * 
		INTO #vwDisciplineStatuses 
		FROM RDS.vwDimDisciplineStatuses 
		WHERE SchoolYear = @SchoolYear
		
		-- 1/12/2024
		CREATE INDEX IX_vwDimDisciplines 
			ON #vwDisciplineStatuses(SchoolYear, DisciplinaryActionTakenMap, DisciplineMethodOfChildrenWithDisabilitiesMap, EducationalServicesAfterRemovalMap, IdeaInterimRemovalMap, IdeaInterimRemovalReasonMap) --INCLUDE (IdeaInterimRemovalCode, IdeaInterimRemovalReasonCode)

		
	--Pull the EL Status into a temp table
		SELECT DISTINCT 
			StudentIdentifierState
			, LeaIdentifierSeaAccountability
			, SchoolIdentifierSea
			, EnglishLearnerStatus
			, EnglishLearner_StatusStartDate
			, EnglishLearner_StatusExitDate
			, SchoolYear
		INTO #tempELStatus
		FROM Staging.PersonStatus
		WHERE SchoolYear = @SchoolYear

	-- Create Index for #tempELStatus 
		CREATE INDEX IX_tempELStatus 
			ON #tempELStatus(StudentIdentifierState, LeaIdentifierSeaAccountability, SchoolIdentifierSea, Englishlearner_StatusStartDate, EnglishLearner_StatusExitDate)
			-- INCLUDE (IdeaInterimRemovalCode, IdeaInterimRemovalReasonCode, DisciplineELStatusCode)

	--Pull the IDEA Disability into a temp table
		SELECT DISTINCT 
			sidt.StudentIdentifierState
			, sidt.LeaIdentifierSeaAccountability
			, sidt.SchoolIdentifierSea
			, sidt.IdeaDisabilityTypeCode
			, sidt.RecordStartDateTime
			, sidt.RecordEndDateTime
			, sidt.SchoolYear
		INTO #tempIdeaDisability
		FROM Staging.IdeaDisabilityType sidt         
			INNER JOIN Staging.ProgramParticipationSpecialEducation sppse
				ON sidt.SchoolYear 									= sppse.SchoolYear
				AND sidt.StudentIdentifierState 					= sppse.StudentIdentifierState
				AND ISNULL(sidt.LeaIdentifierSeaAccountability, '') = ISNULL(sppse.LeaIdentifierSeaAccountability, '')
				AND ISNULL(sidt.SchoolIdentifierSea, '') 			= ISNULL(sppse.SchoolIdentifierSea, '')
				AND sidt.IsPrimaryDisability = 1
				AND ((sidt.RecordStartDateTime <= sppse.ProgramParticipationStartDate and isnull(sidt.RecordEndDateTime, @SYEndDate) > sppse.ProgramParticipationStartDate)
					or (sidt.RecordStartDateTime > sppse.ProgramParticipationStartDate and sidt.RecordStartDateTime < isnull(sppse.ProgramParticipationExitDate, @SYEndDate)))

	-- Create Index for #tempIdeaDisability
		CREATE INDEX IX_ideaDisability 
			ON #tempIdeaDisability(StudentIdentifierState, LeaIdentifierSeaAccountability, SchoolIdentifierSea, RecordStartDateTime, RecordEndDateTime, IdeaDisabilityTypeCode)

	--Pull the IDEA Status into a temp table
		SELECT DISTINCT 
			StudentIdentifierState
			, LeaIdentifierSeaAccountability
			, SchoolIdentifierSea
			, ProgramParticipationStartDate
			, ProgramParticipationExitDate
			, IdeaIndicator
			, IDEAEducationalEnvironmentForEarlyChildhood
			, IDEAEducationalEnvironmentForSchoolAge
			, SchoolYear
		INTO #tempIdeaStatus
		FROM Staging.ProgramParticipationSpecialEducation
		WHERE IDEAIndicator = 1
		AND SchoolYear = @SchoolYear

	-- Create Index for #tempIdeaStatus 
	-- 1/1/2024
		CREATE INDEX IX_ideaStatus 
			ON #tempIdeaStatus (StudentIdentifierState, LeaIdentifierSeaAccountability, SchoolIdentifierSea, ProgramParticipationStartDate, ProgramParticipationExitDate)
		CREATE INDEX IX_ideaStatus1 
			ON #tempIdeaStatus (IDEAIndicator, IDEAEducationalEnvironmentForEarlyChildhood, IDEAEducationalEnvironmentForSchoolAge)

	--Set the Fact Type
		SELECT @FactTypeId = DimFactTypeId 
		FROM rds.DimFactTypes
		WHERE FactTypeCode = 'discipline'

	--Create and load #Facts temp table
		CREATE TABLE #Facts (
			StagingId 										int not null                                                                                                 
			, AgeId   										int null
			, SchoolYearId     								int null
			, K12DemographicId         						int null
			, DisciplineId 									int null
			, FactTypeId        							int null
			, IdeaPartBStatusId  							int null
			, K12SchoolId      								int null
			, K12Student_CurrentId							int null
			, DisciplineCount               				int null
			, FirearmId          							int null
			, GradeLevelId    								int null
			, CTEStatusId      								int null
			, LEAId   										int null                                 
			, RaceId 										int null
			, SEAId   										int null
			, IEUId   										int null
			, DataCollectionId 								int null
			, DisabilityStatusId 							int null 
			, DisciplinaryActionEndDateId  					int null 
			, DisciplinaryActionStartDateId 				int null
			, DisciplineStatusId 							int null 
			, EconomicallyDisadvantagedStatusId 			int null 
			, EnglishLearnerStatusId 						int null 
			, FirearmDisciplineStatusId 					int null 
			, FosterCareStatusId 							int null 
			, HomelessnessStatusId 							int null 
			, ImmigrantStatusId 							int null 
			, IncidentIdentifier 							nvarchar(40) 
			, IncidentStatusId 								int null 
			, IncidentDateId 								int null 
			, MigrantStatusId 								int null 
			, MilitaryStatusId  							int null 
			, NOrDStatusId 									int null 
			, PrimaryDisabilityTypeId 						int null 
			, SecondaryDisabilityTypeId 					int null 
			, TitleIStatusId 								int null 
			, TitleIIIStatusId 								int null 
			, DurationOfDisciplinaryAction 					decimal(18,2)	null 
		)
		INSERT INTO #Facts
		SELECT 
			sd.Id                                         					StagingId
			, rda.DimAgeId                                     	 			AgeId
			, @SchoolYearId													SchoolYearId
			, ISNULL(rdkd.DimK12DemographicId, -1)							K12DemographicId
			, ISNULL(rddisc.DimDisciplineStatusId, -1)						DisciplineId
			, @FactTypeId													FactTypeId
			, ISNULL(rdis.DimIdeaPartBStatusId, -1)							IdeaPartBStatusId
			, ISNULL(rdksch.DimK12SchoolId, -1)								K12SchoolId
			, ISNULL(rdpc.DimPersonId, -1)									K12Student_CurrentId
			, 1																DisciplineCount
			, ISNULL(rdf.DimFirearmId, -1)									FirearmId
			, ISNULL(rgls.DimGradeLevelId, -1)								GradeLevelId
			, -1															CTEStatusId
			, ISNULL(rdl.DimLeaID, -1)										LeaId
			, ISNULL(rdr.DimRaceId, -1)										RaceId
			, ISNULL(rds.DimSeaId, -1)										SeaId
			, -1															IeuId
			, -1															DataCollectionId
			, -1															DisabilityStatusId
			, -1															DisciplinaryActionEndDateId  
			, ISNULL(rds.Get_DimDate(sd.DisciplinaryActionStartDate), -1)	DisciplinaryActionStartDateId
			, ISNULL(rddisc.DimDisciplineStatusId, -1)						DisciplineStatusId
			, -1															EconomicallyDisadvantagedStatusId 
			, ISNULL(rdels.DimEnglishLearnerStatusId, -1)					EnglishLearnerStatusId
			, ISNULL(rdfds.DimFirearmDisciplineStatusId, -1)				FirearmDisciplineStatusId 
			, -1															FosterCareStatusId
			, -1															HomelessnessStatusId
			, -1															ImmigrantStatusId
			, sd.IncidentIdentifier											IncidentIdentifier
			, -1															IncidentStatusId
			, ISNULL(rds.Get_DimDate(sd.IncidentDate), -1)					IncidentDateId
			, -1															MigrantStatusId
			, -1															MilitaryStatusId
			, -1															NOrDStatusId
			, ISNULL(rdidt.DimIdeaDisabilityTypeId, -1)						PrimaryDisabilityTypeId
			, -1															SecondaryDisabilityTypeId
			, -1															TitleIStatusId
			, -1															TitleIIIStatusId
			, ISNULL(sd.DurationOfDisciplinaryAction, 0)					DurationOfDisciplinaryAction

		FROM Staging.Discipline sd 
			JOIN Staging.K12Enrollment ske
				ON sd.SchoolYear 									= ske.SchoolYear
				AND sd.StudentIdentifierState 						= ske.StudentIdentifierState
				AND ISNULL(sd.LeaIdentifierSeaAccountability, '') 	= ISNULL(ske.LeaIdentifierSeaAccountability, '')
				AND ISNULL(sd.SchoolIdentifierSea, '') 				= ISNULL(ske.SchoolIdentifierSea, '')
				AND sd.DisciplinaryActionStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
--			--JOIN RDS.DimSchoolYears rsy
--			--	ON ske.SchoolYear = rsy.SchoolYear
		--seas (rds)                                        
			JOIN RDS.DimSeas rds
				ON sd.DisciplinaryActionStartDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)           
		--age
			JOIN RDS.DimAges rda
				ON RDS.Get_Age(ske.Birthdate, @ChildCountDate) = rda.AgeValue
		--demographics                                
			JOIN RDS.vwDimK12Demographics rdkd
				ON rdkd.SchoolYear = @SchoolYear
				AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
		--dimpeople	(rds) - direct join to DimPeople_Current
			LEFT JOIN RDS.DimPeople_Current rdpc
				ON ske.StudentIdentifierState = rdpc.K12StudentStudentIdentifierState
				AND ISNULL(ske.Birthdate, '1900-01-01') = ISNULL(rdpc.BirthDate, '1900-01-01')
				AND rdpc.IsActiveK12Student = 1
		--program participation special education              
			LEFT JOIN #tempIdeaStatus sppse
				ON sd.SchoolYear 									= sppse.SchoolYear
				AND sd.StudentIdentifierState 						= sppse.StudentIdentifierState
				AND ISNULL(sd.LEAIdentifierSeaAccountability,'') 	= ISNULL(sppse.LeaIdentifierSeaAccountability,'')
				AND ISNULL(sd.SchoolIdentifierSea,'') 				= ISNULL(sppse.SchoolIdentifierSea,'')
				AND sd.DisciplinaryActionStartDate BETWEEN sppse.ProgramParticipationStartDate AND ISNULL(sppse.ProgramParticipationExitDate, @SYEndDate)
		--idea disability type
			LEFT JOIN #tempIdeaDisability sidt
				ON sidt.SchoolYear 									= sd.SchoolYear
				AND sidt.StudentIdentifierState 					= sd.StudentIdentifierState
				AND ISNULL(sidt.LeaIdentifierSeaAccountability, '') = ISNULL(sd.LeaIdentifierSeaAccountability, '')
				AND ISNULL(sidt.SchoolIdentifierSea, '') 			= ISNULL(sd.SchoolIdentifierSea, '')
				AND sd.DisciplinaryActionStartDate BETWEEN sidt.RecordStartDateTime AND ISNULL(sidt.RecordEndDateTime, @SYEndDate)
		--english learner                 
			LEFT JOIN #tempELStatus el
				ON sd.SchoolYear 									= el.SchoolYear
				AND sd.StudentIdentifierState 						= el.StudentIdentifierState
				AND ISNULL(sd.LeaIdentifierSeaAccountability, '') 	= ISNULL(el.LeaIdentifierSeaAccountability, '')
				AND ISNULL(sd.SchoolIdentifierSea, '') 				= ISNULL(el.SchoolIdentifierSea, '')
				AND sd.DisciplinaryActionStartDate BETWEEN el.EnglishLearner_StatusStartDate AND ISNULL(el.EnglishLearner_StatusExitDate, @SYEndDate)
		--leas (rds)
			LEFT JOIN RDS.DimLeas rdl
				ON sd.LeaIdentifierSeaAccountability = rdl.LeaIdentifierSea
				AND sd.DisciplinaryActionStartDate BETWEEN rdl.RecordStartDateTime AND ISNULL(rdl.RecordEndDateTime, @SYEndDate)
		--schools (rds)
			LEFT JOIN RDS.DimK12Schools rdksch
				ON sd.SchoolIdentifierSea = rdksch.SchoolIdentifierSea
				AND sd.DisciplinaryActionStartDate BETWEEN rdksch.RecordStartDateTime AND ISNULL(rdksch.RecordEndDateTime, @SYEndDate)
		-- discipline status (rds)
			LEFT JOIN #vwDisciplineStatuses rddisc
				ON rddisc.SchoolYear = @SchoolYear
				AND ISNULL(sd.DisciplinaryActionTaken, 'MISSING')						= ISNULL(rddisc.DisciplinaryActionTakenMap, rddisc.DisciplinaryActionTakenCode)
				AND ISNULL(sd.DisciplineMethodOfCwd, 'MISSING')                         = ISNULL(rddisc.DisciplineMethodOfChildrenWithDisabilitiesMap, rddisc.DisciplineMethodOfChildrenWithDisabilitiesCode)
				AND ISNULL(CAST(sd.EducationalServicesAfterRemoval AS SMALLINT), -1)   	= ISNULL(rddisc.EducationalServicesAfterRemovalMap, -1)
				AND ISNULL(sd.IdeaInterimRemoval, 'MISSING')                            = ISNULL(rddisc.IdeaInterimRemovalMap, rddisc.IdeaInterimRemovalCode)
				AND ISNULL(sd.IdeaInterimRemovalReason, 'MISSING')                      = ISNULL(rddisc.IdeaInterimRemovalReasonMap, rddisc.IdeaInterimRemovalReasonCode)
		--idea status (rds)	
			LEFT JOIN #vwIdeaStatuses rdis
				ON rdis.SchoolYear = @SchoolYear
				AND ISNULL(CAST(sppse.IdeaIndicator AS SMALLINT), -1)   				= ISNULL(rdis.IdeaIndicatorMap, -1)
				AND rdis.SpecialEducationExitReasonCode = 'MISSING'
				AND ISNULL(sppse.IDEAEducationalEnvironmentForEarlyChildhood,'MISSING') = ISNULL(rdis.IdeaEducationalEnvironmentForEarlyChildhoodMap, rdis.IdeaEducationalEnvironmentForEarlyChildhoodCode)
				AND ISNULL(sppse.IDEAEducationalEnvironmentForSchoolAge,'MISSING')		= ISNULL(rdis.IdeaEducationalEnvironmentForSchoolAgeMap, rdis.IdeaEducationalEnvironmentForSchoolAgeCode)
		--idea disability type (rds)
			LEFT JOIN RDS.vwDimIdeaDisabilityTypes rdidt                
				ON rdidt.SchoolYear = @SchoolYear
                AND ISNULL(sidt.IdeaDisabilityTypeCode, 'MISSING') = ISNULL(rdidt.IdeaDisabilityTypeMap, rdidt.IdeaDisabilityTypeCode)
		--grade levels (rds)
			LEFT JOIN #vwGradeLevels rgls
				ON rgls.SchoolYear = @SchoolYear
				AND ske.GradeLevel = rgls.GradeLevelMap
				AND rgls.GradeLevelTypeDescription = 'Entry Grade Level'
		--race (rds)                                                                      
			LEFT JOIN RDS.vwUnduplicatedRaceMap spr --  Using a view that resolves multiple race records by returinging the value TwoOrMoreRaces
				ON spr.SchoolYear = @SchoolYear
				AND ske.StudentIdentifierState = spr.StudentIdentifierState
				AND ISNULL(ske.LEAIdentifierSeaAccountability,'')	= ISNULL(spr.LeaIdentifierSeaAccountability,'')
				AND ISNULL(ske.SchoolIdentifierSea,'') 				= ISNULL(spr.SchoolIdentifierSea,'')
			LEFT JOIN #vwRaces rdr
				ON rdr.SchoolYear = @SchoolYear
                AND ISNULL(rdr.RaceMap, rdr.RaceCode) =
					CASE
						WHEN ske.HispanicLatinoEthnicity = 1 THEN 'HispanicorLatinoEthnicity'
						WHEN spr.RaceMap IS NOT NULL THEN spr.RaceMap
						ELSE 'Missing'
					END
		--english learner (rds)
			LEFT JOIN #vwEnglishLearnerStatuses rdels
				ON rdels.SchoolYear = @SchoolYear
				AND rdels.PerkinsEnglishLearnerStatusCode = 'MISSING'
				AND (CASE
					WHEN ISNULL(sd.DisciplinaryActionStartDate, '1900-01-01') 
						BETWEEN ISNULL(el.EnglishLearner_StatusStartDate, @SYStartDate) AND ISNULL(el.EnglishLearner_StatusExitDate, @SYEndDate) 
							THEN ISNULL(EnglishLearnerStatus, 0)
					ELSE 0
					END) = ISNULL(rdels.EnglishLearnerStatusMap, -1)
--				AND ISNULL(CAST(sps.EnglishLearnerStatus AS SMALLINT), -1) = ISNULL(rdels.EnglishLearnerStatusMap, -1)
		--firearm disciplines (rds)
			LEFT JOIN RDS.vwDimFirearmDisciplineStatuses rdfds
				ON rdfds.SchoolYear = @SchoolYear
				AND ISNULL(sd.DisciplineMethodFirearm, 'MISSING')   	= ISNULL(rdfds.DisciplineMethodForFirearmsIncidentsMap, rdfds.DisciplineMethodForFirearmsIncidentsCode)
				AND ISNULL(sd.IDEADisciplineMethodFirearm, 'MISSING')   = ISNULL(rdfds.IdeaDisciplineMethodForFirearmsIncidentsMap, rdfds.IdeaDisciplineMethodForFirearmsIncidentsCode) 
		-- firearm type
			LEFT JOIN RDS.vwDimFirearms rdf
				ON rdf.SchoolYear = @SchoolYear
				AND ISNULL(sd.FirearmType, 'MISSING') 	= ISNULL(rdf.FirearmTypeMap, rdf.FirearmTypeCode)
			WHERE (@DebugMode = 0 OR (sd.StudentIdentifierState = @StudentIdentifierState AND sd.SchoolYear = @SchoolYear))

			IF @DebugMode = 1
			BEGIN
				SELECT
					@StudentIdentifierState AS StudentIdentifierState
					, sd.Id AS DisciplineStagingId
					, CASE WHEN sd.Id IS NULL THEN 0 ELSE 1 END AS FoundInDiscipline
					, CASE WHEN EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = sd.Id) THEN 1 ELSE 0 END AS MadeItIntoFacts
					, CASE
						WHEN sd.Id IS NULL THEN 'Staging.Discipline'
						WHEN NOT EXISTS (
							SELECT 1
							FROM Staging.K12Enrollment ske
							WHERE sd.SchoolYear = ske.SchoolYear
								AND sd.StudentIdentifierState = ske.StudentIdentifierState
								AND ISNULL(sd.LeaIdentifierSeaAccountability, '') = ISNULL(ske.LeaIdentifierSeaAccountability, '')
								AND ISNULL(sd.SchoolIdentifierSea, '') = ISNULL(ske.SchoolIdentifierSea, '')
								AND sd.DisciplinaryActionStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
						) THEN 'JOIN Staging.K12Enrollment'
						WHEN sd.DisciplinaryActionStartDate IS NULL OR NOT EXISTS (
							SELECT 1
							FROM RDS.DimSeas rds
							WHERE sd.DisciplinaryActionStartDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)
						) THEN 'JOIN RDS.DimSeas'
						WHEN NOT EXISTS (
							SELECT 1
							FROM Staging.K12Enrollment ske
							JOIN RDS.DimAges rda
								ON RDS.Get_Age(ske.Birthdate, @ChildCountDate) = rda.AgeValue
							WHERE sd.SchoolYear = ske.SchoolYear
								AND sd.StudentIdentifierState = ske.StudentIdentifierState
								AND ISNULL(sd.LeaIdentifierSeaAccountability, '') = ISNULL(ske.LeaIdentifierSeaAccountability, '')
								AND ISNULL(sd.SchoolIdentifierSea, '') = ISNULL(ske.SchoolIdentifierSea, '')
								AND sd.DisciplinaryActionStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
						) THEN 'JOIN RDS.DimAges'
						WHEN NOT EXISTS (
							SELECT 1
							FROM Staging.K12Enrollment ske
							JOIN RDS.vwDimK12Demographics rdkd
								ON rdkd.SchoolYear = @SchoolYear
								AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
							WHERE sd.SchoolYear = ske.SchoolYear
								AND sd.StudentIdentifierState = ske.StudentIdentifierState
								AND ISNULL(sd.LeaIdentifierSeaAccountability, '') = ISNULL(ske.LeaIdentifierSeaAccountability, '')
								AND ISNULL(sd.SchoolIdentifierSea, '') = ISNULL(ske.SchoolIdentifierSea, '')
								AND sd.DisciplinaryActionStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
						) THEN 'JOIN RDS.vwDimK12Demographics'
						WHEN NOT EXISTS (SELECT 1 FROM #Facts f WHERE f.StagingId = sd.Id) THEN 'Unknown - all required joins matched but no #Facts row was inserted'
						ELSE 'Inserted into #Facts'
					END AS DebugResult
					, (SELECT COUNT(1) FROM #Facts) AS FactsRowsForStudent
					, CASE WHEN EXISTS (
						SELECT 1
						FROM Staging.K12Enrollment ske
						WHERE sd.SchoolYear = ske.SchoolYear
							AND sd.StudentIdentifierState = ske.StudentIdentifierState
							AND ISNULL(sd.LeaIdentifierSeaAccountability, '') = ISNULL(ske.LeaIdentifierSeaAccountability, '')
							AND ISNULL(sd.SchoolIdentifierSea, '') = ISNULL(ske.SchoolIdentifierSea, '')
							AND sd.DisciplinaryActionStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
					) THEN 1 ELSE 0 END AS MatchedK12Enrollment
					, CASE WHEN sd.DisciplinaryActionStartDate IS NOT NULL AND EXISTS (
						SELECT 1
						FROM RDS.DimSeas rds
						WHERE sd.DisciplinaryActionStartDate BETWEEN rds.RecordStartDateTime AND ISNULL(rds.RecordEndDateTime, @SYEndDate)
					) THEN 1 ELSE 0 END AS MatchedDimSeas
					, CASE WHEN EXISTS (
						SELECT 1
						FROM Staging.K12Enrollment ske
						JOIN RDS.DimAges rda
							ON RDS.Get_Age(ske.Birthdate, @ChildCountDate) = rda.AgeValue
						WHERE sd.SchoolYear = ske.SchoolYear
							AND sd.StudentIdentifierState = ske.StudentIdentifierState
							AND ISNULL(sd.LeaIdentifierSeaAccountability, '') = ISNULL(ske.LeaIdentifierSeaAccountability, '')
							AND ISNULL(sd.SchoolIdentifierSea, '') = ISNULL(ske.SchoolIdentifierSea, '')
							AND sd.DisciplinaryActionStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
					) THEN 1 ELSE 0 END AS MatchedDimAges
					, CASE WHEN EXISTS (
						SELECT 1
						FROM Staging.K12Enrollment ske
						JOIN RDS.vwDimK12Demographics rdkd
							ON rdkd.SchoolYear = @SchoolYear
							AND ISNULL(ske.Sex, 'MISSING') = ISNULL(rdkd.SexMap, rdkd.SexCode)
						WHERE sd.SchoolYear = ske.SchoolYear
							AND sd.StudentIdentifierState = ske.StudentIdentifierState
							AND ISNULL(sd.LeaIdentifierSeaAccountability, '') = ISNULL(ske.LeaIdentifierSeaAccountability, '')
							AND ISNULL(sd.SchoolIdentifierSea, '') = ISNULL(ske.SchoolIdentifierSea, '')
							AND sd.DisciplinaryActionStartDate BETWEEN ske.EnrollmentEntryDate AND ISNULL(ske.EnrollmentExitDate, @SYEndDate)
					) THEN 1 ELSE 0 END AS MatchedDimK12Demographics
				FROM (SELECT @StudentIdentifierState AS StudentIdentifierState) debugStudent
				LEFT JOIN Staging.Discipline sd
					ON sd.StudentIdentifierState = debugStudent.StudentIdentifierState
					AND sd.SchoolYear = @SchoolYear
				ORDER BY sd.Id

				RETURN
			END

	-- Clear the Fact table for the SY being migrated
		IF ISNULL(@DebugMode, 0) = 0
		BEGIN
			DELETE RDS.FactK12StudentDisciplines
			WHERE SchoolYearId = @SchoolYearId
		END

	--Final insert into RDS.FactK12StudentDisciplines table
		INSERT INTO RDS.FactK12StudentDisciplines (
			SchoolYearId
			, FactTypeId
			, DataCollectionId
			, SeaId
			, IeuId
			, LeaId
			, K12SchoolId
			, K12Student_CurrentId
			, AgeId
			, CteStatusId
			, DisabilityStatusId
			, DisciplinaryActionStartDateId
			, DisciplinaryActionEndDateId
			, DisciplineStatusId
			, EconomicallyDisadvantagedStatusId
			, EnglishLearnerStatusId
			, FirearmId
			, FirearmDisciplineStatusId
			, FosterCareStatusId
			, GradeLevelId
			, HomelessnessStatusId
			, IdeaPartBStatusId
			, ImmigrantStatusId
			, IncidentIdentifier
			, IncidentStatusId
			, IncidentDateId
			, K12DemographicId
			, MigrantStatusId
			, MilitaryStatusId
			, NOrDStatusId
			, RaceId
			, PrimaryDisabilityTypeId
			, SecondaryDisabilityTypeId
			, TitleIStatusId
			, TitleIIIStatusId
			, DurationOfDisciplinaryAction
			, DisciplineCount
		)
		SELECT 
			SchoolYearId
			, FactTypeId
			, DataCollectionId
			, SeaId
			, IeuId
			, LeaId
			, K12SchoolId
			, K12Student_CurrentId
			, AgeId
			, CteStatusId
			, DisabilityStatusId
			, DisciplinaryActionStartDateId
			, DisciplinaryActionEndDateId
			, DisciplineStatusId
			, EconomicallyDisadvantagedStatusId
			, EnglishLearnerStatusId
			, FirearmId
			, FirearmDisciplineStatusId
			, FosterCareStatusId
			, GradeLevelId
			, HomelessnessStatusId
			, IdeaPartBStatusId
			, ImmigrantStatusId
			, IncidentIdentifier
			, IncidentStatusId
			, IncidentDateId
			, K12DemographicId
			, MigrantStatusId
			, MilitaryStatusId
			, NOrDStatusId
			, RaceId
			, PrimaryDisabilityTypeId
			, SecondaryDisabilityTypeId
			, TitleIStatusId
			, TitleIIIStatusId
			, DurationOfDisciplinaryAction
			, DisciplineCount
		FROM #Facts

		ALTER INDEX ALL ON RDS.FactK12StudentDisciplines REBUILD
	
	END TRY
	BEGIN CATCH
		insert into app.DataMigrationHistories
		(DataMigrationHistoryDate, DataMigrationTypeId, DataMigrationHistoryMessage) 
		values	(getutcdate(), 2, 'ERROR: ' + ERROR_MESSAGE())
	END CATCH

END