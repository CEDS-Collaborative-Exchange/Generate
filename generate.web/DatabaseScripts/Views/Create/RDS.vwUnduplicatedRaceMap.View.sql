CREATE VIEW [RDS].[vwUnduplicatedRaceMap] 
AS 
    -- One race per student / LEA / school / school year.
    -- A student is not reported as 'Two or More Races' just because more than one
    -- race row exists for them at a school. Instead, the most recent race is used:
    --   1. Latest Staging.K12PersonRace.RecordStartDateTime
    --   2. Tie: latest Staging.K12Enrollment entry (then exit) date for the enrollment
    --      the race row belongs to (matched on EnrollmentEntryDate)
    --   3. Still tied: lowest InputCode, so the result is repeatable
    -- A student whose own race record is 'Two or More Races' still reports that way.
    SELECT 
        StudentIdentifierState
        , LeaIdentifierSeaAccountability
        , SchoolIdentifierSea
        , RaceMap
        , SchoolYear
    FROM (
        SELECT 
            spr.StudentIdentifierState
            , spr.LeaIdentifierSeaAccountability
            , spr.SchoolIdentifierSea
            , sssrd.InputCode AS RaceMap
            , spr.SchoolYear
            , ROW_NUMBER() OVER (
                PARTITION BY
                    spr.StudentIdentifierState
                    , spr.LeaIdentifierSeaAccountability
                    , spr.SchoolIdentifierSea
                    , spr.SchoolYear
                ORDER BY
                    ISNULL(spr.RecordStartDateTime, '1900-01-01') DESC
                    , ISNULL(enr.EnrollmentEntryDate, '1900-01-01') DESC
                    , ISNULL(enr.EnrollmentExitDate, '9999-12-31') DESC
                    , sssrd.InputCode
            ) AS RaceRank
        FROM Staging.K12PersonRace spr
        JOIN Staging.SourceSystemReferenceData sssrd
            ON spr.RaceType = sssrd.InputCode
            AND spr.SchoolYear = sssrd.SchoolYear
            AND sssrd.TableName = 'RefRace'
        OUTER APPLY (
            SELECT TOP 1
                ske.EnrollmentEntryDate
                , ske.EnrollmentExitDate
            FROM Staging.K12Enrollment ske
            WHERE ske.StudentIdentifierState = spr.StudentIdentifierState
                AND ISNULL(ske.LeaIdentifierSeaAccountability, '') = ISNULL(spr.LeaIdentifierSeaAccountability, '')
                AND ISNULL(ske.SchoolIdentifierSea, '') = ISNULL(spr.SchoolIdentifierSea, '')
                AND ske.SchoolYear = spr.SchoolYear
                AND ske.EnrollmentEntryDate = spr.EnrollmentEntryDate
            ORDER BY ske.EnrollmentExitDate DESC
        ) enr
    ) stagingRaces
    WHERE RaceRank = 1
