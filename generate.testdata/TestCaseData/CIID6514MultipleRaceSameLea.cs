using generate.core.Helpers.TestDataHelper;
using generate.core.Models.Staging;
using generate.testdata.Interfaces;
using System;
using System.Globalization;
using System.Linq;

namespace generate.testdata.TestCaseData
{
    // CIID-6514: a student with race rows at two schools in the SAME LEA must keep one race per
    // school enrollment. The fact-load race join used to match on school OR LEA, so each enrollment
    // also picked up the other school's race and the student was counted under both races.
    // CIID5128MulipleRace only uses schools in different LEAs, so it never exercised that join.
    public static class CIID6514MultipleRaceSameLea
    {
        public static void AppendTestCaseData(StagingTestDataObject testData, Random rnd, ITestDataHelper testDataHelper, int schoolYear)
        {
            // Two different schools in the same LEA.
            var schools = testData.K12Organizations
                .Where(o => !string.IsNullOrEmpty(o.LeaIdentifierSea) && !string.IsNullOrEmpty(o.SchoolIdentifierSea))
                .GroupBy(o => o.LeaIdentifierSea)
                .FirstOrDefault(g => g.Select(o => o.SchoolIdentifierSea).Distinct().Count() > 1);

            if (schools == null)
            {
                return;
            }

            var schoolA = schools.First();
            var schoolB = schools.First(o => o.SchoolIdentifierSea != schoolA.SchoolIdentifierSea);
            var lea = schoolA.LeaIdentifierSea;

            DateTime Date(string monthDay, int year) => DateTime.Parse(monthDay + "/" + year, CultureInfo.InvariantCulture);
            var syStart = Date("7/1", schoolYear - 1);
            var syEnd = Date("6/30", schoolYear);

            // An extra race row at a school the student is already enrolled in. raceStart drives
            // RDS.vwUnduplicatedRaceMap's "most recent race" pick; linkedEntry ties the race row to
            // one specific enrollment (used to break a tie on raceStart).
            void AddRace(string id, K12Organization school, string race, DateTime raceStart, DateTime? linkedEntry = null)
            {
                testData.PersonRaces.Add(new K12PersonRace()
                {
                    StudentIdentifierState = id,
                    LeaIdentifierSeaAccountability = lea,
                    SchoolIdentifierSea = school.SchoolIdentifierSea,
                    RaceType = race,
                    SchoolYear = schoolYear.ToString(),
                    EnrollmentEntryDate = linkedEntry,
                    RecordStartDateTime = raceStart,
                    RecordEndDateTime = syEnd
                });
            }

            void AddStudent(string id, K12Organization school, string race, DateTime entry, DateTime exit, bool addRace = true)
            {
                testData.K12Enrollments.Add(new K12Enrollment()
                {
                    StudentIdentifierState = id,
                    LeaIdentifierSeaAccountability = lea,
                    SchoolIdentifierSea = school.SchoolIdentifierSea,
                    Birthdate = Date("12/03", schoolYear - 15),
                    EnrollmentEntryDate = entry,
                    EnrollmentExitDate = exit,
                    FirstName = id,
                    LastOrSurname = race,
                    HispanicLatinoEthnicity = false,
                    ExitOrWithdrawalType = "1908",
                    SchoolYear = schoolYear.ToString(),
                    GradeLevel = "10",
                    Sex = "Male"
                });

                if (addRace)
                {
                    testData.PersonRaces.Add(new K12PersonRace()
                    {
                        StudentIdentifierState = id,
                        LeaIdentifierSeaAccountability = lea,
                        SchoolIdentifierSea = school.SchoolIdentifierSea,
                        RaceType = race,
                        SchoolYear = schoolYear.ToString(),
                        RecordStartDateTime = entry,
                        RecordEndDateTime = exit
                    });
                }

                testData.ProgramParticipationSpecialEducations.Add(new ProgramParticipationSpecialEducation()
                {
                    StudentIdentifierState = id,
                    LeaIdentifierSeaAccountability = lea,
                    SchoolIdentifierSea = school.SchoolIdentifierSea,
                    SchoolYear = schoolYear.ToString(),
                    IdeaEducationalEnvironmentForSchoolAge = "RC80",
                    ProgramParticipationStartDate = entry,
                    ProgramParticipationExitDate = exit,
                    SpecialEducationExitReason = "Transferred",
                    IdeaIndicator = true
                });

                testData.IdeaDisabilityTypes.Add(new IdeaDisabilityType()
                {
                    StudentIdentifierState = id,
                    LeaIdentifierSeaAccountability = lea,
                    SchoolIdentifierSea = school.SchoolIdentifierSea,
                    IdeaDisabilityTypeCode = "Emotionaldisturbance",
                    IsPrimaryDisability = true,
                    SchoolYear = Convert.ToInt16(schoolYear),
                    RecordStartDateTime = entry,
                    RecordEndDateTime = exit
                });
            }

            // Case 1: mid-year transfer between two schools in one LEA, different race at each school.
            // Expected: School A enrollment = White only, School B enrollment = BlackorAfricanAmerican only.
            AddStudent("CIID6514Case1", schoolA, "White", syStart, Date("12/15", schoolYear - 1));
            AddStudent("CIID6514Case1", schoolB, "BlackorAfricanAmerican", Date("12/16", schoolYear - 1), syEnd);

            // Case 2: enrolled at both schools all year, different race at each school.
            // Expected: one row per school, each with that school's race (no TwoOrMoreRaces, no cross-over).
            AddStudent("CIID6514Case2", schoolA, "White", syStart, syEnd);
            AddStudent("CIID6514Case2", schoolB, "BlackorAfricanAmerican", syStart, syEnd);

            // Case 3 (control): enrolled at both schools all year, same race at each school.
            // Expected: one White row per school.
            AddStudent("CIID6514Case3", schoolA, "White", syStart, syEnd);
            AddStudent("CIID6514Case3", schoolB, "White", syStart, syEnd);

            // The cases below put more than one race at the SAME school. RDS.vwUnduplicatedRaceMap
            // keeps the most recent race instead of reporting DemographicRaceTwoOrMoreRaces.

            // Case 4: one enrollment, race changes partway through the year.
            // Expected: BlackorAfricanAmerican only (latest RecordStartDateTime).
            AddStudent("CIID6514Case4", schoolA, "White", syStart, syEnd);
            AddRace("CIID6514Case4", schoolA, "BlackorAfricanAmerican", Date("10/1", schoolYear - 1));

            // Case 5: two enrollments at the same school, both race rows start on the same date,
            // each tied to a different enrollment. Expected: White only (race from the later enrollment;
            // alphabetical order alone would have picked BlackorAfricanAmerican).
            var case5Entry2 = Date("1/5", schoolYear);
            AddStudent("CIID6514Case5", schoolA, "BlackorAfricanAmerican", syStart, Date("12/20", schoolYear - 1), addRace: false);
            AddStudent("CIID6514Case5", schoolA, "White", case5Entry2, syEnd, addRace: false);
            AddRace("CIID6514Case5", schoolA, "BlackorAfricanAmerican", syStart, syStart);
            AddRace("CIID6514Case5", schoolA, "White", syStart, case5Entry2);

            // Case 6: complete tie (same start date, no enrollment link).
            // Expected: Asian only (lowest race code, so the pick is repeatable).
            AddStudent("CIID6514Case6", schoolA, "White", syStart, syEnd);
            AddRace("CIID6514Case6", schoolA, "Asian", syStart);
        }
    }
}
