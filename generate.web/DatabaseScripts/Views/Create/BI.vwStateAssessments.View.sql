CREATE VIEW [BI].[vwStateAssessments]
  AS 
  
    SELECT 
        f.SchoolYearId
      , f.K12StudentId
	  , f.K12Student_CurrentId
      , f.SeaId
      , f.LeaId
	  , ISNULL(lea.LeaIdentifierSea, 'MISSING') as LeaIdentifierSea
	  , ISNULL(lea.LeaOrganizationName, 'MISSING') as LeaOrganizationName
      , f.K12SchoolId
	  , f.AssessmentId
	  , f.AssessmentRegistrationId
	  , f.AssessmentPerformanceLevelId
      , f.K12DemographicId
      , f.GradeLevelWhenAssessedId
      , f.IdeaPartBStatusId
      , f.EconomicallyDisadvantagedStatusId
      , f.EnglishLearnerStatusId
      , f.FosterCareStatusId
      , f.HomelessnessStatusId
      , f.ImmigrantStatusId
      , f.MigrantStatusId
      , f.MilitaryStatusId
	  , f.PrimaryDisabilityTypeId
	  , race.RaceId
	  , dbaaf.AccessibilityFeatureId
      , f.FactK12StudentAssessmentId
      , f.AssessmentCount
	  , ISNULL(proficiency.ProficiencyStatus, 'MISSING') as ProficiencyStatus
    FROM rds.FactK12StudentAssessments f
	INNER JOIN rds.DimLeas lea 
		ON f.LeaId = lea.DimLeaID
	INNER JOIN rds.DimK12Schools sch 
		ON f.K12SchoolId = sch.DimK12SchoolId
	LEFT JOIN (select distinct FactK12StudentAssessmentId, RaceId from rds.BridgeK12StudentAssessmentRaces) race 
		ON f.FactK12StudentAssessmentId = race.FactK12StudentAssessmentId
	LEFT JOIN (select distinct FactK12StudentAssessmentId, AccessibilityFeatureId from rds.BridgeK12StudentAssessmentAccessibilityFeatures) dbaaf 
		ON f.FactK12StudentAssessmentId = dbaaf.FactK12StudentAssessmentId
	LEFT JOIN (
			select distinct  fact.K12StudentId,  fact.SchoolYearId, fact.AssessmentPerformanceLevelId,
			case 
				WHEN assmntPerfLevl.AssessmentPerformanceLevelIdentifier ='MISSING' THEN 'MISSING'
				when CAST(SUBSTRING( assmntPerfLevl.AssessmentPerformanceLevelIdentifier, 2,1) as int ) >= CAST( tgglAssmnt.ProficientOrAboveLevel as int) THEN  'PROFICIENT'		
				when CAST(SUBSTRING( assmntPerfLevl.AssessmentPerformanceLevelIdentifier, 2,1) as int ) < CAST( tgglAssmnt.ProficientOrAboveLevel as int)  THEN  'NOTPROFICIENT'
				else 'MISSING' 
			end as ProficiencyStatus
			from
			rds.FactK12StudentAssessments fact
			inner join RDS.DimAssessments assmnt on fact.AssessmentId = assmnt.DimAssessmentId 
			inner join RDS.DimGradeLevels grades on fact.GradeLevelWhenAssessedId = grades.DimGradeLevelId
			inner join RDS.DimAssessmentPerformanceLevels assmntPerfLevl on fact.AssessmentPerformanceLevelId = assmntPerfLevl.DimAssessmentPerformanceLevelId
			left join APP.ToggleAssessments tgglAssmnt ON tgglAssmnt.Grade = grades.GradeLevelCode and tgglAssmnt.Subject = assmnt.AssessmentAcademicSubjectEdFactsCode	
														AND tgglAssmnt.AssessmentTypeCode = assmnt.AssessmentTypeAdministeredCode
	) proficiency on f.K12StudentId = proficiency.K12StudentId and f.SchoolYearId = proficiency.SchoolYearId and f.AssessmentPerformanceLevelId = proficiency.AssessmentPerformanceLevelId
