    IF COL_LENGTH('RDS.FactSchoolPerformanceIndicators', 'SchoolYearId') IS NULL
    BEGIN
        ALTER TABLE RDS.FactSchoolPerformanceIndicators ADD SchoolYearId INT NULL;
    END
	
--update the fact tables that use IdeaStatus to the new Part B column name

    IF COL_LENGTH('RDS.FactK12AccessibleEducationMaterialAssignments', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12AccessibleEducationMaterialAssignments', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12AccessibleEducationMaterialAssignments].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactK12StudentAssessments', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12StudentAssessments', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12StudentAssessments].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactK12StudentAssessmentsResultAggregates', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12StudentAssessmentsResultAggregates', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12StudentAssessmentsResultAggregates].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactK12GraduationCohorts', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12GraduationCohorts', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12GraduationCohorts].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactK12ProgramParticipations', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12ProgramParticipations', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12ProgramParticipations].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactK12StudentCounts', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12StudentCounts', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12StudentCounts].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactK12StudentDisciplines', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12StudentDisciplines', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12StudentDisciplines].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactK12StudentEnrollments', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactK12StudentEnrollments', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactK12StudentEnrollments].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactSchoolPerformanceIndicators', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactSchoolPerformanceIndicators', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactSchoolPerformanceIndicators].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;

    IF COL_LENGTH('RDS.FactSpecialEducation', 'IdeaPartBStatusId') IS NULL
        AND COL_LENGTH('RDS.FactSpecialEducation', 'IdeaStatusId') IS NOT NULL
	BEGIN
		EXEC sp_rename
			N'[RDS].[FactSpecialEducation].[IdeaStatusId]',
			N'IdeaPartBStatusId',
			N'COLUMN';
	END;
    
