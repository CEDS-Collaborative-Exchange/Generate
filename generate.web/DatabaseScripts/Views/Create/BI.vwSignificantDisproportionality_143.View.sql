CREATE VIEW [BI].[vwSignificantDisproportionality_143] AS

--================================================================================================
-- Discipline
--================================================================================================
WITH
DisciplineFilteredFactData 
AS
	(
SELECT		 		Fact.K12StudentId
					, Fact.PrimaryDisabilityTypeID 
					, Fact.SchoolYearId
					, rdp.K12StudentStudentIdentifierState
					, Schools.SchoolIdentifierSea
					, Fact.LeaId
					, Fact.RaceId
					, LEAs.LeaIdentifierSea
					, LEAs.LeaIdentifierNces
					, Fact.IdeaPartBStatusId					
					, Fact.GradeLevelId
					, Fact.AgeId					
					, rdds.DisciplineMethodOfChildrenWithDisabilitiesEdFactsCode
					, rdds.DisciplinaryActionTakenEdFactsCode
					, rdds.IdeaInterimRemovalEdFactsCode
					, rdds.IdeaInterimRemovalReasonEdFactsCode
					, rdds.EducationalServicesAfterRemovalEdFactsCode
					, Fact.DurationOfDisciplinaryAction
					, Fact.DisciplineCount
					, 1 AS DisciplineStudentCount
					, SeaId
		FROM   		RDS.FactK12StudentDisciplines	Fact
		JOIN		RDS.DimSchoolYears				SchoolYears		ON Fact.SchoolYearId		= SchoolYears.DimSchoolYearId	
		LEFT JOIN  	RDS.DimPeople					rdp				on fact.K12StudentId		= rdp.DimPersonId
		LEFT JOIN  	RDS.DimLeas                     LEAs            ON Fact.LeaId               = LEAs.DimLeaId
		LEFT JOIN  	RDS.DimK12Schools               Schools         ON Fact.K12SchoolId         = Schools.DimK12SchoolId
		LEFT JOIN  	RDS.DimIdeaPartBStatuses		rdis 			ON fact.IdeaPartBStatusId	= rdis.DimIdeaPartBStatusId
		LEFT JOIN   RDS.DimAges                     Ages            ON Fact.AgeId               = Ages.DimAgeId      
		LEFT JOIN   RDS.DimRaces                    Races           ON Fact.RaceId              = Races.DimRaceId
		LEFT JOIN  	RDS.DimIdeaDisabilityTypes		IDEADisability  ON Fact.PrimaryDisabilityTypeId = IDEADisability.DimIdeaDisabilityTypeId
		LEFT JOIN 	RDS.DimDisciplineStatuses		rdds 			ON fact.DisciplineStatusId = rdds.DimDisciplineStatusId
		WHERE 1 = 1
		
		AND rdis.IdeaEducationalEnvironmentForSchoolAgeCode <> 'PPPS'
			and rdis.IdeaIndicatorEdFactsCode = 'IDEA'
			and (rdds.DisciplineMethodOfChildrenWithDisabilitiesCode <> 'MISSING'
				or rdds.DisciplinaryActionTakenCode IN ('03086', '03087')
				or rdds.IdeaInterimRemovalReasonCode <> 'MISSING'
				or rdds.IdeaInterimRemovalCode <> 'MISSING')
		AND Ages.AgeValue >= 3 and Ages.AgeValue <= 21
	),
Aggregate143
AS
	(
		SELECT		fact.K12StudentId								
					, fact.SchoolYearId
					, fact.LeaId
					, fact.RaceId
					, fact.LeaIdentifierSea
					, fact.LeaIdentifierNces
					, sum(isnull(fact.DisciplineCount, 0)) AS DisciplineCount
					
		FROM		DisciplineFilteredFactData AS fact
		GROUP BY	fact.SchoolYearId, fact.LeaId, fact.LeaIdentifierSea,LeaIdentifierNces, fact.K12StudentId, fact.RaceId
		HAVING 		SUM(fact.DurationOfDisciplinaryAction) >= 0.5 
	),
Flattened143
AS
	(					
		SELECT		 
					rc143.LeaId
					, rc143.RaceID
					, Count(rc143.DisciplineCount) AS DisciplineCount
					, rc143.SchoolYearID
					, rc143.LeaIdentifierSea
					, rc143.LeaIdentifierNces
		FROM		Aggregate143 AS rc143
		GROUP BY	rc143.SchoolYearID, rc143.LeaId, rc143.RaceID, rc143.LeaIdentifierSea, rc143.LeaIdentifierNces
	),
LEA143
AS 
	(
		SELECT					
					rc143.SchoolYearId
					, rc143.LeaId
					, rc143.RaceId
					, rc143.LeaIdentifierSea
					, rc143.LeaIdentifierNces
					, rc143.DisciplineCount
		FROM		Flattened143 AS rc143
	)

	SELECT		*
	FROM		LEA143			AS rc143