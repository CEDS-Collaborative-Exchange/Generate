SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

BEGIN TRY

    /* ---------------------------------------------------------------------------------
       0. Pre-checks
       --------------------------------------------------------------------------------- */
    DECLARE @missing NVARCHAR(MAX) = N'';

    SELECT @missing = @missing + N' RDS.' + t.TableName
    FROM (VALUES (N'DimSchoolYears'), (N'DimFactTypes'), (N'DimAges'), (N'DimRaces'),
                 (N'DimK12Schools'), (N'DimIdeaDisabilityTypes'), (N'DimPeople_Current'),
                 (N'DimEarlyLearningOrganizations')) t (TableName)
    WHERE OBJECT_ID(N'RDS.' + t.TableName, N'U') IS NULL;

    IF OBJECT_ID(N'RDS.DimIdeaStatuses', N'U') IS NULL
       AND OBJECT_ID(N'RDS.DimIDEAPartBStatuses', N'U') IS NULL
        SET @missing = @missing + N' RDS.DimIdeaStatuses';

    IF @missing <> N''
    BEGIN
        SET @missing = N'Wrong database or baseline. Missing table(s):' + @missing;
        THROW 50001, @missing, 1;
    END;

    IF OBJECT_ID(N'RDS.DimIdeaStatuses', N'U') IS NOT NULL
       AND OBJECT_ID(N'RDS.DimIDEAPartBStatuses', N'U') IS NOT NULL
        THROW 50002, N'Both RDS.DimIdeaStatuses and RDS.DimIDEAPartBStatuses exist as tables. Resolve this before continuing.', 1;

    BEGIN TRANSACTION;

    /* ---------------------------------------------------------------------------------
       1. Rename DimIdeaStatuses to DimIDEAPartBStatuses
          Data, foreign keys from other tables and extended properties are all kept.
       --------------------------------------------------------------------------------- */
    IF OBJECT_ID(N'RDS.DimIdeaStatuses', N'U') IS NOT NULL
    BEGIN
        PRINT N'Renaming RDS.DimIdeaStatuses to RDS.DimIDEAPartBStatuses';
        EXEC sys.sp_rename N'RDS.DimIdeaStatuses', N'DimIDEAPartBStatuses';
    END;

    IF COL_LENGTH(N'RDS.DimIDEAPartBStatuses', N'DimIdeaStatusId') IS NOT NULL
        EXEC sys.sp_rename N'RDS.DimIDEAPartBStatuses.DimIdeaStatusId', N'DimIDEAPartBStatusId', N'COLUMN';

    -- Bring this table's own primary key, default and index names in line with its new name.
    DECLARE @renameSql NVARCHAR(MAX) = N'';

    SELECT @renameSql = @renameSql
        + N'EXEC sys.sp_rename N''RDS.' + QUOTENAME(o.name) + N''', N'''
        + REPLACE(o.name, N'DimIdeaStatuses', N'DimIDEAPartBStatuses') + N''', N''OBJECT'';' + NCHAR(10)
    FROM sys.objects o
    WHERE o.parent_object_id = OBJECT_ID(N'RDS.DimIDEAPartBStatuses')
      AND o.type IN ('PK', 'D')
      AND o.name LIKE N'%DimIdeaStatuses%';

    SELECT @renameSql = @renameSql
        + N'EXEC sys.sp_rename N''RDS.DimIDEAPartBStatuses.' + QUOTENAME(i.name) + N''', N'''
        + REPLACE(i.name, N'DimIdeaStatuses', N'DimIDEAPartBStatuses') + N''', N''INDEX'';' + NCHAR(10)
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID(N'RDS.DimIDEAPartBStatuses')
      AND i.is_primary_key = 0
      AND i.is_unique_constraint = 0
      AND i.name LIKE N'%DimIdeaStatuses%';

    EXEC sys.sp_executesql @renameSql;

    /* ---------------------------------------------------------------------------------
       2. Add OrganizationName to DimEarlyLearningOrganizations
          Nullable, because existing rows have no name to put in it.
       --------------------------------------------------------------------------------- */
    IF COL_LENGTH(N'RDS.DimEarlyLearningOrganizations', N'OrganizationName') IS NULL
    BEGIN
        PRINT N'Adding RDS.DimEarlyLearningOrganizations.OrganizationName';
        ALTER TABLE [RDS].[DimEarlyLearningOrganizations] ADD [OrganizationName] NVARCHAR (200) NULL;
    END;

    /* ---------------------------------------------------------------------------------
       3. DimSexes
       --------------------------------------------------------------------------------- */
    IF OBJECT_ID(N'RDS.DimSexes', N'U') IS NULL
    BEGIN
        PRINT N'Creating RDS.DimSexes';
        CREATE TABLE [RDS].[DimSexes] (
            [DimSexId]       INT            IDENTITY (1, 1) NOT NULL,
            [SexCode]        NVARCHAR (50)  CONSTRAINT [DF_DimSexes_SexCode] DEFAULT ('MISSING') NOT NULL,
            [SexDescription] NVARCHAR (200) CONSTRAINT [DF_DimSexes_SexDescription] DEFAULT ('MISSING') NOT NULL,
            [SexEdFactsCode] NVARCHAR (50)  CONSTRAINT [DF_DimSexes_SexEdFactsCode] DEFAULT ('MISSING') NOT NULL,
            CONSTRAINT [PK_DimSexes] PRIMARY KEY CLUSTERED ([DimSexId] ASC)
        );
        CREATE NONCLUSTERED INDEX [IX_DimSexes_SexCode] ON [RDS].[DimSexes] ([SexCode] ASC);
        CREATE NONCLUSTERED INDEX [IX_DimSexes_SexEdFactsCode] ON [RDS].[DimSexes] ([SexEdFactsCode] ASC);
    END;

    /* ---------------------------------------------------------------------------------
       4. DimIDEAPartCStatuses
          The proposal defines no EDFacts code column for the eligibility category.
       --------------------------------------------------------------------------------- */
    IF OBJECT_ID(N'RDS.DimIDEAPartCStatuses', N'U') IS NULL
    BEGIN
        PRINT N'Creating RDS.DimIDEAPartCStatuses';
        CREATE TABLE [RDS].[DimIDEAPartCStatuses] (
            [DimIDEAPartCStatusId]                    INT            IDENTITY (1, 1) NOT NULL,
            [IdeaIndicatorCode]                       NVARCHAR (50)  CONSTRAINT [DF_DimIDEAPartCStatuses_IdeaIndicatorCode] DEFAULT ('MISSING') NOT NULL,
            [IdeaIndicatorDescription]                NVARCHAR (200) CONSTRAINT [DF_DimIDEAPartCStatuses_IdeaIndicatorDescription] DEFAULT ('MISSING') NOT NULL,
            [IdeaIndicatorEdFactsCode]                NVARCHAR (50)  CONSTRAINT [DF_DimIDEAPartCStatuses_IdeaIndicatorEdFactsCode] DEFAULT ('MISSING') NOT NULL,
            [SpecialEducationExitReasonCode]          NVARCHAR (50)  CONSTRAINT [DF_DimIDEAPartCStatuses_SpecialEducationExitReasonCode] DEFAULT ('MISSING') NOT NULL,
            [SpecialEducationExitReasonDescription]   NVARCHAR (200) CONSTRAINT [DF_DimIDEAPartCStatuses_SpecialEducationExitReasonDescription] DEFAULT ('MISSING') NOT NULL,
            [SpecialEducationExitReasonEdFactsCode]   NVARCHAR (100) CONSTRAINT [DF_DimIDEAPartCStatuses_SpecialEducationExitReasonEdFactsCode] DEFAULT ('MISSING') NOT NULL,
            [IDEAPartCEligibilityCategoryCode]        NVARCHAR (50)  CONSTRAINT [DF_DimIDEAPartCStatuses_IDEAPartCEligibilityCategoryCode] DEFAULT ('MISSING') NOT NULL,
            [IDEAPartCEligibilityCategoryDescription] NVARCHAR (200) CONSTRAINT [DF_DimIDEAPartCStatuses_IDEAPartCEligibilityCategoryDescription] DEFAULT ('MISSING') NOT NULL,
            CONSTRAINT [PK_DimIDEAPartCStatuses] PRIMARY KEY CLUSTERED ([DimIDEAPartCStatusId] ASC)
        );
        CREATE NONCLUSTERED INDEX [IX_DimIDEAPartCStatuses_Codes]
            ON [RDS].[DimIDEAPartCStatuses] ([SpecialEducationExitReasonCode] ASC, [IDEAPartCEligibilityCategoryCode] ASC, [IdeaIndicatorCode] ASC);
        CREATE NONCLUSTERED INDEX [IX_DimIDEAPartCStatuses_SpecialEducationExitReasonEdFactsCode]
            ON [RDS].[DimIDEAPartCStatuses] ([SpecialEducationExitReasonEdFactsCode] ASC);
    END;

    /* ---------------------------------------------------------------------------------
       5. DimEarlyChildhoodSettings
       --------------------------------------------------------------------------------- */
    IF OBJECT_ID(N'RDS.DimEarlyChildhoodSettings', N'U') IS NULL
    BEGIN
        PRINT N'Creating RDS.DimEarlyChildhoodSettings';
        CREATE TABLE [RDS].[DimEarlyChildhoodSettings] (
            [DimEarlyChildhoodSettingId]        INT            IDENTITY (1, 1) NOT NULL,
            [EarlyChildhoodSettingCode]         NVARCHAR (50)  CONSTRAINT [DF_DimEarlyChildhoodSettings_EarlyChildhoodSettingCode] DEFAULT ('MISSING') NOT NULL,
            [EarlyChildhoodSettingDescription]  NVARCHAR (200) CONSTRAINT [DF_DimEarlyChildhoodSettings_EarlyChildhoodSettingDescription] DEFAULT ('MISSING') NOT NULL,
            [EarlyChildhoodSettingEdFactsCode]  NVARCHAR (100) CONSTRAINT [DF_DimEarlyChildhoodSettings_EarlyChildhoodSettingEdFactsCode] DEFAULT ('MISSING') NOT NULL,
            CONSTRAINT [PK_DimEarlyChildhoodSettings] PRIMARY KEY CLUSTERED ([DimEarlyChildhoodSettingId] ASC)
        );
        CREATE NONCLUSTERED INDEX [IX_DimEarlyChildhoodSettings_EarlyChildhoodSettingCode]
            ON [RDS].[DimEarlyChildhoodSettings] ([EarlyChildhoodSettingCode] ASC);
        CREATE NONCLUSTERED INDEX [IX_DimEarlyChildhoodSettings_EarlyChildhoodSettingEdFactsCode]
            ON [RDS].[DimEarlyChildhoodSettings] ([EarlyChildhoodSettingEdFactsCode] ASC);
    END;

    /* ---------------------------------------------------------------------------------
       6. DimTransitionPlanIndicators
       --------------------------------------------------------------------------------- */
    IF OBJECT_ID(N'RDS.DimTransitionPlanIndicators', N'U') IS NULL
    BEGIN
        PRINT N'Creating RDS.DimTransitionPlanIndicators';
        CREATE TABLE [RDS].[DimTransitionPlanIndicators] (
            [DimTransitionPlanIndicatorId]                          INT            IDENTITY (1, 1) NOT NULL,
            [IdeaPartCReferralPartBEligibilityIndicatorCode]        NVARCHAR (50)  CONSTRAINT [DF_DimTransitionPlanIndicators_IdeaPartCReferralPartBEligibilityIndicatorCode] DEFAULT ('MISSING') NOT NULL,
            [IdeaPartCReferralPartBEligibilityIndicatorDescription] NVARCHAR (200) CONSTRAINT [DF_DimTransitionPlanIndicators_IdeaPartCReferralPartBEligibilityIndicatorDescription] DEFAULT ('MISSING') NOT NULL,
            [IdeaPartCReferralPartBEligibilityIndicatorEdFactsCode] NVARCHAR (50)  CONSTRAINT [DF_DimTransitionPlanIndicators_IdeaPartCReferralPartBEligibilityIndicatorEdFactsCode] DEFAULT ('MISSING') NOT NULL,
            CONSTRAINT [PK_DimTransitionPlanIndicators] PRIMARY KEY CLUSTERED ([DimTransitionPlanIndicatorId] ASC)
        );
        CREATE NONCLUSTERED INDEX [IX_DimTransitionPlanIndicators_IdeaPartCReferralPartBEligibilityIndicatorCode]
            ON [RDS].[DimTransitionPlanIndicators] ([IdeaPartCReferralPartBEligibilityIndicatorCode] ASC);
    END;

    /* ---------------------------------------------------------------------------------
       7. FactEarlyChildhood
       --------------------------------------------------------------------------------- */
    IF OBJECT_ID(N'RDS.FactEarlyChildhood', N'U') IS NULL
    BEGIN
        PRINT N'Creating RDS.FactEarlyChildhood';
        CREATE TABLE [RDS].[FactEarlyChildhood] (
            [FactEarlyChildhoodId]           INT    IDENTITY (1, 1) NOT NULL,
            [SchoolYearId]                   INT    CONSTRAINT [DF_FactEarlyChildhood_SchoolYearId] DEFAULT ((-1)) NOT NULL,
            [DimFactTypeId]                  INT    CONSTRAINT [DF_FactEarlyChildhood_DimFactTypeId] DEFAULT ((-1)) NOT NULL,
            [DimEarlyLearningOrganizationId] INT    CONSTRAINT [DF_FactEarlyChildhood_DimEarlyLearningOrganizationId] DEFAULT ((-1)) NOT NULL,
            [ELChild_CurrentId]              BIGINT CONSTRAINT [DF_FactEarlyChildhood_ELChild_CurrentId] DEFAULT ((-1)) NOT NULL,
            [AgeId]                          INT    CONSTRAINT [DF_FactEarlyChildhood_AgeId] DEFAULT ((-1)) NOT NULL,
            [SexId]                          INT    CONSTRAINT [DF_FactEarlyChildhood_SexId] DEFAULT ((-1)) NOT NULL,
            [RaceId]                         INT    CONSTRAINT [DF_FactEarlyChildhood_RaceId] DEFAULT ((-1)) NOT NULL,
            [ChildCount]                     INT    NULL,
            [PartCIdeaStatusId]              INT    CONSTRAINT [DF_FactEarlyChildhood_PartCIdeaStatusId] DEFAULT ((-1)) NOT NULL,
            [EarlyChildhoodSettingId]        INT    CONSTRAINT [DF_FactEarlyChildhood_EarlyChildhoodSettingId] DEFAULT ((-1)) NOT NULL,
            [TransitionPlanIndicatorId]      INT    CONSTRAINT [DF_FactEarlyChildhood_TransitionPlanIndicatorId] DEFAULT ((-1)) NOT NULL,
            [PartBIdeaStatusId]              INT    CONSTRAINT [DF_FactEarlyChildhood_PartBIdeaStatusId] DEFAULT ((-1)) NOT NULL,
            [K12SchoolId]                    INT    CONSTRAINT [DF_FactEarlyChildhood_K12SchoolId] DEFAULT ((-1)) NOT NULL,
            [PrimaryDisabilityTypeId]        INT    CONSTRAINT [DF_FactEarlyChildhood_PrimaryDisabilityTypeId] DEFAULT ((-1)) NOT NULL,
            CONSTRAINT [PK_FactEarlyChildhood] PRIMARY KEY CLUSTERED ([FactEarlyChildhoodId] ASC),
            CONSTRAINT [FK_FactEarlyChildhood_SchoolYearId] FOREIGN KEY ([SchoolYearId]) REFERENCES [RDS].[DimSchoolYears] ([DimSchoolYearId]),
            CONSTRAINT [FK_FactEarlyChildhood_DimFactTypeId] FOREIGN KEY ([DimFactTypeId]) REFERENCES [RDS].[DimFactTypes] ([DimFactTypeId]),
            CONSTRAINT [FK_FactEarlyChildhood_DimEarlyLearningOrganizationId] FOREIGN KEY ([DimEarlyLearningOrganizationId]) REFERENCES [RDS].[DimEarlyLearningOrganizations] ([DimEarlyLearningOrganizationId]),
            CONSTRAINT [FK_FactEarlyChildhood_ELChild_CurrentId] FOREIGN KEY ([ELChild_CurrentId]) REFERENCES [RDS].[DimPeople_Current] ([DimPersonId]),
            CONSTRAINT [FK_FactEarlyChildhood_AgeId] FOREIGN KEY ([AgeId]) REFERENCES [RDS].[DimAges] ([DimAgeId]),
            CONSTRAINT [FK_FactEarlyChildhood_SexId] FOREIGN KEY ([SexId]) REFERENCES [RDS].[DimSexes] ([DimSexId]),
            CONSTRAINT [FK_FactEarlyChildhood_RaceId] FOREIGN KEY ([RaceId]) REFERENCES [RDS].[DimRaces] ([DimRaceId]),
            CONSTRAINT [FK_FactEarlyChildhood_PartCIdeaStatusId] FOREIGN KEY ([PartCIdeaStatusId]) REFERENCES [RDS].[DimIDEAPartCStatuses] ([DimIDEAPartCStatusId]),
            CONSTRAINT [FK_FactEarlyChildhood_EarlyChildhoodSettingId] FOREIGN KEY ([EarlyChildhoodSettingId]) REFERENCES [RDS].[DimEarlyChildhoodSettings] ([DimEarlyChildhoodSettingId]),
            CONSTRAINT [FK_FactEarlyChildhood_TransitionPlanIndicatorId] FOREIGN KEY ([TransitionPlanIndicatorId]) REFERENCES [RDS].[DimTransitionPlanIndicators] ([DimTransitionPlanIndicatorId]),
            CONSTRAINT [FK_FactEarlyChildhood_PartBIdeaStatusId] FOREIGN KEY ([PartBIdeaStatusId]) REFERENCES [RDS].[DimIDEAPartBStatuses] ([DimIDEAPartBStatusId]),
            CONSTRAINT [FK_FactEarlyChildhood_K12SchoolId] FOREIGN KEY ([K12SchoolId]) REFERENCES [RDS].[DimK12Schools] ([DimK12SchoolId]),
            CONSTRAINT [FK_FactEarlyChildhood_PrimaryDisabilityTypeId] FOREIGN KEY ([PrimaryDisabilityTypeId]) REFERENCES [RDS].[DimIdeaDisabilityTypes] ([DimIdeaDisabilityTypeId])
        );
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_SchoolYearId] ON [RDS].[FactEarlyChildhood] ([SchoolYearId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_DimFactTypeId] ON [RDS].[FactEarlyChildhood] ([DimFactTypeId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_DimEarlyLearningOrganizationId] ON [RDS].[FactEarlyChildhood] ([DimEarlyLearningOrganizationId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_ELChild_CurrentId] ON [RDS].[FactEarlyChildhood] ([ELChild_CurrentId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_AgeId] ON [RDS].[FactEarlyChildhood] ([AgeId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_SexId] ON [RDS].[FactEarlyChildhood] ([SexId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_RaceId] ON [RDS].[FactEarlyChildhood] ([RaceId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_PartCIdeaStatusId] ON [RDS].[FactEarlyChildhood] ([PartCIdeaStatusId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_EarlyChildhoodSettingId] ON [RDS].[FactEarlyChildhood] ([EarlyChildhoodSettingId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_TransitionPlanIndicatorId] ON [RDS].[FactEarlyChildhood] ([TransitionPlanIndicatorId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_PartBIdeaStatusId] ON [RDS].[FactEarlyChildhood] ([PartBIdeaStatusId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_K12SchoolId] ON [RDS].[FactEarlyChildhood] ([K12SchoolId] ASC);
        CREATE NONCLUSTERED INDEX [IXFK_FactEarlyChildhood_PrimaryDisabilityTypeId] ON [RDS].[FactEarlyChildhood] ([PrimaryDisabilityTypeId] ASC);
    END;

    /* ---------------------------------------------------------------------------------
       8. CEDS extended properties for the 15 new, mapped columns
          - Existing columns marked "needs update" are left alone: the proposal asks for a
            mapping review before those are changed.
          - DimTransitionPlanIndicators has none until its new CEDS element exists.
          - Definition text comes from the CEDS warehouse project. For 000356 and 001656 the
            latest available there is from CEDS V11; check it against V14.
       --------------------------------------------------------------------------------- */
    DECLARE @elements TABLE (GlobalId NVARCHAR(10) PRIMARY KEY, Element NVARCHAR(200), Definition NVARCHAR(3000) NULL);
    INSERT INTO @elements (GlobalId, Element, Definition) VALUES
        (N'000151', N'IDEA Indicator', N'A person having intellectual disability; hearing impairment, including deafness; speech or language impairment; visual impairment, including blindness; serious emotional disturbance (hereafter referred to as emotional disturbance); orthopedic impairment; autism; traumatic brain injury; developmental delay; other health impairment; specific learning disability; deaf-blindness; or multiple disabilities and who, by reason thereof, receive special education and related services under the Individuals with Disabilities Education Act (IDEA) according to an Individualized Education Program (IEP), Individual Family Service Plan (IFSP), or service plan.'),
        (N'000204', N'Organization Name', N'The name of a non-person entity such as an organization, institution, agency or business.'),
        (N'000255', N'Sex', N'The concept describing the biological traits that distinguish the males and females of a species.'),
        (N'000260', N'Special Education Exit Reason', N'The reason children who were in special education at the start of the reporting period were not in special education at the end of the reporting period.'),
        (N'000356', N'Early Childhood Setting', N'The site or setting in which early childhood care, education, and/or services are provided.'),
        (N'001656', N'IDEA Part C Eligibility Category', N'The category under which a person under 3 years of age is eligible for early intervention services under IDEA Part C.');

    DECLARE @columns TABLE (TableName SYSNAME, ColumnName SYSNAME, GlobalId NVARCHAR(10));
    INSERT INTO @columns (TableName, ColumnName, GlobalId) VALUES
        (N'DimEarlyLearningOrganizations', N'OrganizationName',                        N'000204'),
        (N'DimSexes',                      N'SexCode',                                 N'000255'),
        (N'DimSexes',                      N'SexDescription',                          N'000255'),
        (N'DimSexes',                      N'SexEdFactsCode',                          N'000255'),
        (N'DimIDEAPartCStatuses',          N'IdeaIndicatorCode',                       N'000151'),
        (N'DimIDEAPartCStatuses',          N'IdeaIndicatorDescription',                N'000151'),
        (N'DimIDEAPartCStatuses',          N'IdeaIndicatorEdFactsCode',                N'000151'),
        (N'DimIDEAPartCStatuses',          N'SpecialEducationExitReasonCode',          N'000260'),
        (N'DimIDEAPartCStatuses',          N'SpecialEducationExitReasonDescription',   N'000260'),
        (N'DimIDEAPartCStatuses',          N'SpecialEducationExitReasonEdFactsCode',   N'000260'),
        (N'DimIDEAPartCStatuses',          N'IDEAPartCEligibilityCategoryCode',        N'001656'),
        (N'DimIDEAPartCStatuses',          N'IDEAPartCEligibilityCategoryDescription', N'001656'),
        (N'DimEarlyChildhoodSettings',     N'EarlyChildhoodSettingCode',               N'000356'),
        (N'DimEarlyChildhoodSettings',     N'EarlyChildhoodSettingDescription',        N'000356'),
        (N'DimEarlyChildhoodSettings',     N'EarlyChildhoodSettingEdFactsCode',        N'000356');

    DECLARE @tableName SYSNAME, @columnName SYSNAME, @propName SYSNAME, @propValue NVARCHAR(3000);

    DECLARE props CURSOR LOCAL STATIC FORWARD_ONLY READ_ONLY FOR
        SELECT c.TableName, c.ColumnName, p.PropName, p.PropValue
        FROM @columns c
        INNER JOIN @elements e ON e.GlobalId = c.GlobalId
        CROSS APPLY (VALUES
            (N'MS_Description', CAST(N'See the CEDS_GlobalId, CEDS_Element, CEDS_URL, and CEDS_Def_Desc extended properties.' AS NVARCHAR(3000))),
            (N'CEDS_GlobalId',  CAST(e.GlobalId AS NVARCHAR(3000))),
            (N'CEDS_Element',   CAST(e.Element AS NVARCHAR(3000))),
            (N'CEDS_URL',       CAST(N'https://ceds.ed.gov/element/' + e.GlobalId AS NVARCHAR(3000))),
            (N'CEDS_Def_Desc',  e.Definition)
        ) p (PropName, PropValue)
        WHERE p.PropValue IS NOT NULL
          AND NOT EXISTS (
                SELECT 1
                FROM sys.extended_properties ep
                INNER JOIN sys.columns sc ON sc.object_id = ep.major_id AND sc.column_id = ep.minor_id
                WHERE ep.class = 1
                  AND ep.major_id = OBJECT_ID(N'RDS.' + c.TableName)
                  AND sc.name = c.ColumnName
                  AND ep.name = p.PropName);

    OPEN props;
    FETCH NEXT FROM props INTO @tableName, @columnName, @propName, @propValue;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC sys.sp_addextendedproperty
              @name = @propName, @value = @propValue
            , @level0type = N'SCHEMA', @level0name = N'RDS'
            , @level1type = N'TABLE',  @level1name = @tableName
            , @level2type = N'COLUMN', @level2name = @columnName;
        FETCH NEXT FROM props INTO @tableName, @columnName, @propName, @propValue;
    END;
    CLOSE props;
    DEALLOCATE props;

    COMMIT TRANSACTION;
    PRINT N'Schema changes complete.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'Schema changes failed and were rolled back.';
    THROW;
END CATCH;
