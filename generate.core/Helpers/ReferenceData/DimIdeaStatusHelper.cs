using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;
using generate.core.Models.RDS;

namespace generate.core.Helpers.ReferenceData
{
    public static class DimIdeaPartBStatusHelper
    {
        public static List<DimIdeaPartBStatus> GetData()
        {


            var data = new List<DimIdeaPartBStatus>();

            /*
            select 'data.Add(new DimIdeaPartBStatus() { 
            DimIdeaPartBStatusId = ' + convert(varchar(20), DimIdeaPartBStatusId) + ',
            BasisOfExitId = ' + convert(varchar(20), BasisOfExitId) + ',
            BasisOfExitEdFactsCode = "' + BasisOfExitEdFactsCode + '",
            DisabilityId = ' + convert(varchar(20), DisabilityId) + ',
            DisabilityEdFactsCode = "' + DisabilityEdFactsCode + '",
            EducEnvId = ' + convert(varchar(20), EducEnvId) + ',
            EducEnvEdFactsCode = "' + EducEnvEdFactsCode + '",
			IDEAIndicatorId = ' + convert(varchar(20), IDEAIndicatorId) + ',
            IDEAIndicatorEdFactsCode = "' + IDEAIndicatorEdFactsCode + '"
			});'
            from rds.DimIdeaPartBStatuses
            */

            return data;

        }
    }
}
