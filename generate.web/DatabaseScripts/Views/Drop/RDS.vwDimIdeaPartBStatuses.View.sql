IF  EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[RDS].[vwDimIdeaPartBStatuses]'))
DROP VIEW [RDS].[vwDimIdeaPartBStatuses]

IF  EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[RDS].[vwDimIdeaStatuses]'))
DROP VIEW [RDS].[vwDimIdeaStatuses]