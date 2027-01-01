/* =====================================================================================
   CEDS Data Warehouse - IDEA Part C to Part B 619 Transition Report
   SCRIPT 2 OF 2 (REQUIRED): REFERENCE DATA FOR THE NEW DIMENSIONS
 
   Run after script 1. One transaction; safe to re-run (only missing rows are added).
 
   Adds       the -1 'MISSING' row to each dimension that FactEarlyChildhood defaults to
              the code values for the four new dimensions
              Part C exit reasons with corrected FS901 EDFacts codes (proposal section 1.3)
 
   STILL TO DO - NEEDS A DECISION
     1. DimEarlyChildhoodSettings.EarlyChildhoodSettingEdFactsCode is loaded as 'MISSING'.
        The proposal says to use the FS902 setting codes but does not list them, or say how
        the seven CEDS settings map to them.
     2. The Part C exit reason rows are NOT removed from DimIDEAPartBStatuses. Existing fact
        rows may point at them, and Died applies to both Part B and Part C.
   ===================================================================================== */

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    IF OBJECT_ID(N'RDS.FactEarlyChildhood', N'U') IS NULL
        THROW 50003, N'RDS.FactEarlyChildhood does not exist. Run script 1 first.', 1;

    BEGIN TRANSACTION;

    /* ---- -1 'MISSING' rows ---- */
    IF NOT EXISTS (SELECT 1 FROM RDS.DimSexes WHERE DimSexId = -1)
    BEGIN
        SET IDENTITY_INSERT RDS.DimSexes ON;
        INSERT INTO RDS.DimSexes (DimSexId, SexCode, SexDescription, SexEdFactsCode)
        VALUES (-1, N'MISSING', N'MISSING', N'MISSING');
        SET IDENTITY_INSERT RDS.DimSexes OFF;
    END;

    IF NOT EXISTS (SELECT 1 FROM RDS.DimIDEAPartCStatuses WHERE DimIDEAPartCStatusId = -1)
    BEGIN
        SET IDENTITY_INSERT RDS.DimIDEAPartCStatuses ON;
        INSERT INTO RDS.DimIDEAPartCStatuses
            (DimIDEAPartCStatusId, IdeaIndicatorCode, IdeaIndicatorDescription, IdeaIndicatorEdFactsCode,
             SpecialEducationExitReasonCode, SpecialEducationExitReasonDescription, SpecialEducationExitReasonEdFactsCode,
             IDEAPartCEligibilityCategoryCode, IDEAPartCEligibilityCategoryDescription)
        VALUES (-1, N'MISSING', N'MISSING', N'MISSING', N'MISSING', N'MISSING', N'MISSING', N'MISSING', N'MISSING');
        SET IDENTITY_INSERT RDS.DimIDEAPartCStatuses OFF;
    END;

    IF NOT EXISTS (SELECT 1 FROM RDS.DimEarlyChildhoodSettings WHERE DimEarlyChildhoodSettingId = -1)
    BEGIN
        SET IDENTITY_INSERT RDS.DimEarlyChildhoodSettings ON;
        INSERT INTO RDS.DimEarlyChildhoodSettings
            (DimEarlyChildhoodSettingId, EarlyChildhoodSettingCode, EarlyChildhoodSettingDescription, EarlyChildhoodSettingEdFactsCode)
        VALUES (-1, N'MISSING', N'MISSING', N'MISSING');
        SET IDENTITY_INSERT RDS.DimEarlyChildhoodSettings OFF;
    END;

    IF NOT EXISTS (SELECT 1 FROM RDS.DimTransitionPlanIndicators WHERE DimTransitionPlanIndicatorId = -1)
    BEGIN
        SET IDENTITY_INSERT RDS.DimTransitionPlanIndicators ON;
        INSERT INTO RDS.DimTransitionPlanIndicators
            (DimTransitionPlanIndicatorId, IdeaPartCReferralPartBEligibilityIndicatorCode,
             IdeaPartCReferralPartBEligibilityIndicatorDescription, IdeaPartCReferralPartBEligibilityIndicatorEdFactsCode)
        VALUES (-1, N'MISSING', N'MISSING', N'MISSING');
        SET IDENTITY_INSERT RDS.DimTransitionPlanIndicators OFF;
    END;

    -- The standard CEDS population script does not add a -1 row to this existing table.
    IF NOT EXISTS (SELECT 1 FROM RDS.DimEarlyLearningOrganizations WHERE DimEarlyLearningOrganizationId = -1)
    BEGIN
        SET IDENTITY_INSERT RDS.DimEarlyLearningOrganizations ON;
        INSERT INTO RDS.DimEarlyLearningOrganizations (DimEarlyLearningOrganizationId, OrganizationName, StateLicensedFacilityCapacity)
        VALUES (-1, N'MISSING', NULL);
        SET IDENTITY_INSERT RDS.DimEarlyLearningOrganizations OFF;
    END;

    /* ---- DimSexes: same values and EDFacts codes as DimK12Demographics ---- */
    INSERT INTO RDS.DimSexes (SexCode, SexDescription, SexEdFactsCode)
    SELECT v.Code, v.Descr, v.EdFacts
    FROM (VALUES
        (N'Female',      N'Female',       N'F'),
        (N'Male',        N'Male',         N'M'),
        (N'NotSelected', N'Not selected', N'MISSING')
    ) v (Code, Descr, EdFacts)
    WHERE NOT EXISTS (SELECT 1 FROM RDS.DimSexes d WHERE d.SexCode = v.Code);

    /* ---- DimIDEAPartCStatuses: every combination of 11 exit reasons (FS901 codes from
            proposal section 1.3), 4 eligibility categories and 3 IDEA indicator values ---- */
    INSERT INTO RDS.DimIDEAPartCStatuses
        (IdeaIndicatorCode, IdeaIndicatorDescription, IdeaIndicatorEdFactsCode,
         SpecialEducationExitReasonCode, SpecialEducationExitReasonDescription, SpecialEducationExitReasonEdFactsCode,
         IDEAPartCEligibilityCategoryCode, IDEAPartCEligibilityCategoryDescription)
    SELECT i.Code, i.Descr, i.EdFacts, x.Code, x.Descr, x.EdFacts, c.Code, c.Descr
    FROM (VALUES
        (N'MISSING', N'MISSING', N'MISSING'),
        (N'Yes',     N'Yes',     N'IDEA'),
        (N'No',      N'No',      N'MISSING')
    ) i (Code, Descr, EdFacts)
    CROSS JOIN (VALUES
        (N'MISSING',                                      N'MISSING',                                                        N'MISSING'),
        (N'PartCNoLongerEligible',                        N'No longer eligible for Part C prior to reaching age three.',     N'NOLGRELGPTC'),
        (N'PartBEligibleExitingPartC',                    N'Part B eligible, exiting Part C.',                               N'PTBELIGEXTPTC'),
        (N'PartBEligibleContinuingPartC',                 N'Part B eligible, continuing in Part C.',                         N'PTBELIGCONTPTC'),
        (N'NotPartBEligibleExitingPartCWithReferrals',    N'Not eligible for Part B, exit with referrals to other programs.', N'NTELIGPTBEXTRF'),
        (N'NotPartBEligibleExitingPartCWithoutReferrals', N'Not eligible for Part B, exit with no referrals.',               N'NTELIGPTBEXTNRF'),
        (N'PartBEligibilityNotDeterminedExitingPartC',    N'Part B eligibility not determined.',                             N'PTBELIGNTDETOTH'),
        (N'Died',                                         N'Died',                                                           N'D'),
        (N'MovedOutOfState',                              N'Moved out of State',                                             N'MVDOUTOFSTE'),
        (N'WithdrawalByParent',                           N'Withdrawal by parent (or guardian).',                            N'WTHDRWLBYPRNT'),
        (N'Unreachable',                                  N'Attempts to contact the parent and/or child were unsuccessful.', N'ATMTCNTCTUNSCFL')
    ) x (Code, Descr, EdFacts)
    CROSS JOIN (VALUES
        (N'MISSING',            N'MISSING'),
        (N'AtRisk',             N'At-risk'),
        (N'DevelopmentalDelay', N'Developmental Delay'),
        (N'DiagnosedCondition', N'Diagnosed Condition')
    ) c (Code, Descr)
    WHERE NOT EXISTS (
        SELECT 1 FROM RDS.DimIDEAPartCStatuses d
        WHERE d.IdeaIndicatorCode = i.Code
          AND d.SpecialEducationExitReasonCode = x.Code
          AND d.IDEAPartCEligibilityCategoryCode = c.Code);

    /* ---- DimEarlyChildhoodSettings: CEDS element 000356 ----
       TODO: replace the last column with the FS902 Setting (Part C) codes. */
    INSERT INTO RDS.DimEarlyChildhoodSettings
        (EarlyChildhoodSettingCode, EarlyChildhoodSettingDescription, EarlyChildhoodSettingEdFactsCode)
    SELECT v.Code, v.Descr, v.EdFacts
    FROM (VALUES
        (N'CenterBased',        N'Center-based (including a school setting)',    N'MISSING'),
        (N'CenterBasedSpecial', N'Center-based for children with special needs', N'MISSING'),
        (N'CommunityBased',     N'Community-based (outside the child''s home)',  N'MISSING'),
        (N'FamilyChildCare',    N'Family Child Care Home (Provider''s Home)',    N'MISSING'),
        (N'HomeBased',          N'Home-based (Child''s Home)',                   N'MISSING'),
        (N'LocallyDesigned',    N'Locally designed',                             N'MISSING'),
        (N'MultiSetting',       N'Multi-setting',                                N'MISSING')
    ) v (Code, Descr, EdFacts)
    WHERE NOT EXISTS (SELECT 1 FROM RDS.DimEarlyChildhoodSettings d WHERE d.EarlyChildhoodSettingCode = v.Code);

    /* ---- DimTransitionPlanIndicators: the proposal gives no EDFacts codes for Yes / No ---- */
    INSERT INTO RDS.DimTransitionPlanIndicators
        (IdeaPartCReferralPartBEligibilityIndicatorCode, IdeaPartCReferralPartBEligibilityIndicatorDescription,
         IdeaPartCReferralPartBEligibilityIndicatorEdFactsCode)
    SELECT v.Code, v.Descr, v.EdFacts
    FROM (VALUES (N'Yes', N'Yes', N'MISSING'), (N'No', N'No', N'MISSING')) v (Code, Descr, EdFacts)
    WHERE NOT EXISTS (SELECT 1 FROM RDS.DimTransitionPlanIndicators d
                      WHERE d.IdeaPartCReferralPartBEligibilityIndicatorCode = v.Code);

    COMMIT TRANSACTION;

    -- Expected on a first run: 4, 132, 8, 3
    SELECT N'DimSexes' AS TableName, COUNT(*) AS TotalRows FROM RDS.DimSexes
    UNION ALL SELECT N'DimIDEAPartCStatuses', COUNT(*) FROM RDS.DimIDEAPartCStatuses
    UNION ALL SELECT N'DimEarlyChildhoodSettings', COUNT(*) FROM RDS.DimEarlyChildhoodSettings
    UNION ALL SELECT N'DimTransitionPlanIndicators', COUNT(*) FROM RDS.DimTransitionPlanIndicators;

    -- Any row returned here is an existing dimension that still lacks its -1 row. Add it before
    -- loading facts that rely on the -1 default.
    SELECT v.TableName AS DimensionMissingMinusOneRow
    FROM (VALUES
        (N'DimSchoolYears',         (SELECT COUNT(*) FROM RDS.DimSchoolYears WHERE DimSchoolYearId = -1)),
        (N'DimFactTypes',           (SELECT COUNT(*) FROM RDS.DimFactTypes WHERE DimFactTypeId = -1)),
        (N'DimPeople_Current',      (SELECT COUNT(*) FROM RDS.DimPeople_Current WHERE DimPersonId = -1)),
        (N'DimAges',                (SELECT COUNT(*) FROM RDS.DimAges WHERE DimAgeId = -1)),
        (N'DimRaces',               (SELECT COUNT(*) FROM RDS.DimRaces WHERE DimRaceId = -1)),
        (N'DimIDEAPartBStatuses',   (SELECT COUNT(*) FROM RDS.DimIDEAPartBStatuses WHERE DimIDEAPartBStatusId = -1)),
        (N'DimK12Schools',          (SELECT COUNT(*) FROM RDS.DimK12Schools WHERE DimK12SchoolId = -1)),
        (N'DimIdeaDisabilityTypes', (SELECT COUNT(*) FROM RDS.DimIdeaDisabilityTypes WHERE DimIdeaDisabilityTypeId = -1))
    ) v (TableName, Found)
    WHERE v.Found = 0;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'Reference data load failed and was rolled back.';
    THROW;
END CATCH;
