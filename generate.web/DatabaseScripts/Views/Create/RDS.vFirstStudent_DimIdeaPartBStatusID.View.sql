
CREATE VIEW [RDS].[vFirstStudent_DimIdeaPartBStatusID] AS
  SELECT MIN(K12StudentID) as K12StudentID, K12SchoolID, SchoolYearId, FactTypeId, IdeaPartBStatusId
    FROM rds.FactK12StudentCounts fact
   WHERE K12SchoolID <> -1 and K12StudentID <> -1 
   GROUP BY K12SchoolID, SchoolYearId, FactTypeId, IdeaPartBStatusId

