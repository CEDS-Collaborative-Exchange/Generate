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

            void AddStudent(string id, K12Organization school, string race, DateTime entry, DateTime exit)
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
        }
    }
}
