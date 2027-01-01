CREATE VIEW [Debug].[vwExiting_FactTable] AS

	SELECT	Fact.K12Student_CurrentId
			, Students.K12StudentStudentIdentifierState
			, Students.BirthDate
			, Students.FirstName
			, Students.LastOrSurname
			, Students.MiddleName
			, Demo.SexCode
			, Demo.SexEdFactsCode
			, SEAs.StateANSICode
			, SEAs.StateAbbreviationCode
			, SEAs.StateAbbreviationDescription
			, SEAs.SeaOrganizationIdentifierSea
			, SEAs.SeaOrganizationName
			, LEAs.LeaIdentifierSea
			, LEAs.LeaIdentifierNces
			, LEAs.LeaOrganizationName
			, LEAs.ReportedFederally		AS LeaReportedFederally
			, Schools.SchoolIdentifierSea
			, Schools.NameOfInstitution
			, Schools.SchoolOperationalStatus
			, Schools.SchoolTypeCode
			, Schools.ReportedFederally		AS SchoolReportedFederally
			
			, Ages.AgeEdFactsCode
			, Races.RaceEdFactsCode
			, Grades.GradeLevelEdFactsCode

			--Primary Disability
			, IDEADisability.IdeaDisabilityTypeEdFactsCode
			--IDEA Indicator
			, IDEAStatus.IdeaIndicatorEdFactsCode
			--Exit Reason
			, IDEAStatus.SpecialEducationExitReasonEdFactsCode
			--English Learner
			, ELStatus.EnglishLearnerStatusEdFactsCode
			, SchoolYears.SchoolYear
			, Fact.SeaId
			, Fact.LeaId
			, Fact.K12SchoolId


 	FROM		RDS.FactK12StudentCounts   			Fact
	JOIN		RDS.DimSchoolYears					SchoolYears			ON Fact.SchoolYearId			= SchoolYears.DimSchoolYearId	
	JOIN		RDS.DimSchoolYearDataMigrationTypes DMT					ON SchoolYears.dimschoolyearid	= DMT.dimschoolyearid		
	LEFT JOIN	RDS.DimPeople_Current				Students			ON Fact.K12Student_CurrentId	= Students.DimPersonId			AND Students.IsActiveK12Student = 1
	LEFT JOIN	RDS.DimSeas							SEAs				ON Fact.SeaId					= SEAs.DimSeaId
	LEFT JOIN	RDS.DimLeas							LEAs				ON Fact.LeaId					= LEAs.DimLeaId
	LEFT JOIN	RDS.DimK12Schools					Schools				ON Fact.K12SchoolId				= Schools.DimK12SchoolId
	LEFT JOIN	RDS.DimIdeaPartBStatuses			IDEAStatus			ON Fact.IdeaPartBStatusId		= IDEAStatus.DimIdeaPartBStatusId
    LEFT JOIN   RDS.DimIdeaDisabilityTypes         	IDEADisability  	ON Fact.PrimaryDisabilityTypeId	= IDEADisability.DimIdeaDisabilityTypeId
	LEFT JOIN	RDS.DimK12Demographics				Demo				ON Fact.K12DemographicId		= Demo.DimK12DemographicId
	LEFT JOIN	RDS.DimEnglishLearnerStatuses		ELStatus			ON Fact.EnglishLearnerStatusId	= ELStatus.DimEnglishLearnerStatusId
	LEFT JOIN	RDS.DimAges							Ages				ON Fact.AgeId					= Ages.DimAgeId      
	LEFT JOIN	RDS.DimRaces						Races				ON Fact.RaceId					= Races.DimRaceId
	LEFT JOIN	RDS.DimGradeLevels					Grades				ON Fact.GradeLevelId			= Grades.DimGradeLevelId
	--uncomment/modify the where clause conditions as necessary for validation
	WHERE 1 = 1
	--2 ways to select by SchoolYear, use 1 or the other, not both
	--the next 2 conditions set the SchoolYear selected to the one from the most recent RDS migration
		AND DMT.IsSelected = 1
		AND DMT.DataMigrationTypeId = 3
	--or comment out the lines above and just set the SchoolYear
		--AND SchoolYears.SchoolYear = 2023
	AND Fact.FactTypeId = 4 
