using generate.core.Config;
using generate.core.Interfaces.Repositories.App;
using generate.core.Interfaces.Services;
using generate.core.Models.RDS;
using generate.infrastructure.Contexts;
using generate.infrastructure.Services;
using generate.web.Config;
using Hangfire;
using Hangfire.Logging;
using Hangfire.SqlServer;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.PlatformAbstractions;
using System;
using System.Collections.Generic;
using System.CommandLine;
using System.CommandLine.Parsing;
using System.Reflection;
using static generate.overnighttest.Utils;
namespace generate.overnighttest
{
    public class Worker
    {
        
        // Directory where this application is running
        private string? appDir;
        private string[] programArgs;
        /// <summary>
        /// Only run pre dmc once if testing only
        /// when --migrate or --testallfact or --testfilespec --testfacttype
        /// 
        /// </summary>
        private bool runPreDmc = true;
        public Worker(string[] args)
        {
            this.programArgs = args;
        }
        private IServiceProvider? serviceProvider;
        private int schoolyear = DateTime.Now.Year;

        /// <summary>
        /// In-process Hangfire server that executes the migration jobs this tool enqueues.
        /// Kept alive for the whole run (disposed at the end of Start) so the run does not
        /// depend on a separate generate.background instance being up against the same database.
        /// </summary>
        private BackgroundJobServer? hangfireServer;

        private static readonly string[] RequiredDataConnectionNames =
        [
            "AppDbContextConnection",
            "StagingDbContextConnection",
            "ODSDbContextConnection",
            "RDSDbContextConnection"
        ];

        /// <summary>
        /// Intiliazes and Register Service with Dependency Injections
        /// Such as DbContext and Services
        /// </summary>
        /// <param name="configuration"></param>
        /// <param name="services"></param>
        private static void ConfigureServices(IConfigurationRoot configuration, IServiceCollection services)
        {
            services.AddOptions();
            services.Configure<AppSettings>(configuration.GetSection("AppSettings"));
            services.Configure<DataSettings>(configuration.GetSection("Data"));

            
            services
               .AddDbContext<AppDbContext>(options =>
                    options.UseSqlServer(configuration["Data:AppDbContextConnection"]))
               .AddDbContext<StagingDbContext>(options =>
                    options.UseSqlServer(configuration["Data:StagingDbContextConnection"]))
               .AddDbContext<IDSDbContext>(options =>
                    options.UseSqlServer(configuration["Data:ODSDbContextConnection"]))
               .AddDbContext<RDSDbContext>(options =>
                    options.UseSqlServer(configuration["Data:RDSDbContextConnection"]));

            services.AddLogging();



            AppConfiguration.ConfigureCoreServices(services);
            services.AddScoped<IMigrationService, MigrationService>();

        }

        /// <summary>
        /// Parses argument  and returns Dictionary with
        ///   Util.CommandType as key and value associated with argument
        /// 
        /// <param name="args"></param>
        /// <returns>Dictionary key as CommandType and value of the argument
        /// --testallfact 123 , will be key TEST_FACT_TYPE_OPTION and value as 123
        /// </returns>
        /// </summary>
        private Dictionary<CommandType, string> ParseArgumentAndBuildCommand()
        {
            RootCommand rootCommand = new("Program to run over night test");
            rootCommand.Options.Add(MIGRATION_OPTION);
            rootCommand.Options.Add(TEST_ALL_FACT_OPTION);
            rootCommand.Options.Add(TEST_FILE_SPEC_OPTION);
            rootCommand.Options.Add(TEST_FACT_TYPE_OPTION);
            rootCommand.Options.Add(ENABLE_TEST_OPTION);
            rootCommand.Options.Add(DISABLE_TEST_OPTION);

            rootCommand.Options.Add(SCHOOL_YEAR_OPTION);
            var commandToValue = new Dictionary<CommandType, string>();

            //RootCommand rootCommand = BuildRootCommand(commandToValue);
            ParseResult parsedResult = rootCommand.Parse(programArgs);

            //This dictionary will have track what commandOption type came in the argument and value for it
            // eg. -testfilespec should have 002,005
            // eg. -enabletest should have FS002,FS005 so on
            Console.Out.WriteLine("ParseResultValue:" + parsedResult);
            Console.Out.WriteLine("ParseResultValue Errors:" + parsedResult.Errors.Count);
            // on error exit and log the reason
            if (parsedResult.Errors.Count > 0)
            {
                foreach (ParseError parseError in parsedResult.Errors)
                {
                    Console.Error.WriteLine(parseError.Message);
                }
                ExitWithCode(EXIT_CODES.ParseArgumentAndBuildCommand);

            }

            // if --migrate passed set value 
            string? migrateFactsValue = parsedResult.GetValue(MIGRATION_OPTION);
            if (migrateFactsValue != null)
            {
                migrateFactsValue = migrateFactsValue.ToUpper();
                Console.WriteLine($"Adding option:{MIGRATION_OPTION}");
                commandToValue.Add(CommandType.MIGRATE, migrateFactsValue);
            }
            else
            {
                Console.WriteLine($"Not Adding option:{MIGRATION_OPTION}");
            }

            // if --testallfact passed set value as true    
            if (parsedResult.GetValue(TEST_ALL_FACT_OPTION))
            {
                Console.WriteLine($"Adding option:{TEST_ALL_FACT_OPTION}");
                commandToValue.Add(CommandType.TEST_ALL_FACT, bool.TrueString);
            }
            else
            {
                Console.WriteLine($"Not Adding option:{TEST_ALL_FACT_OPTION}");
            }

            // --schoolyear 2025 is just an argument , does not translate command
            if (parsedResult.GetValue(SCHOOL_YEAR_OPTION) > 0)
            {
                schoolyear = parsedResult.GetValue(SCHOOL_YEAR_OPTION);
                Console.Out.WriteLine($"School year option came as value:{schoolyear}");

            }

            // only parse command options that return string , 
            var optionToCommandType = new Dictionary<Option<string>, CommandType>
            {
                {TEST_FILE_SPEC_OPTION,CommandType.TEST_FACT_BY_SPEC },
                {TEST_FACT_TYPE_OPTION,CommandType.TEST_FACT_BY_TYPE },
                {ENABLE_TEST_OPTION,CommandType.ENABLE_TEST },
                {DISABLE_TEST_OPTION,CommandType.DISABLE_TEST }
            };

            // building each command option type to value that was provided
            foreach (var (option, commandType) in optionToCommandType)
            {
                Console.WriteLine($"Processing option:{option} => commandType:{commandType}");
                string? optionValue = parsedResult.GetValue(option);
                if (optionValue != null && !EMPTY_STRING.Equals(optionValue))
                {
                    if (commandToValue.Count > 0)
                    {
                        Console.Error.WriteLine($"{commandType} is not allowed with this combination of argumens: [{string.Join(", ", programArgs)}]");
                        ExitWithCode(EXIT_CODES.ParseArgumentAndBuildCommand);
                    }
                    Console.WriteLine($"Current commandToValue size: {commandToValue.Count}");
                    Console.WriteLine($"Adding option:{option} => {commandType},with value:{optionValue}");
                    commandToValue.Add(commandType, optionValue);

                }
                else
                {
                    Console.WriteLine($"Not Adding option:{option} value not correct");
                }

            }


            Console.WriteLine($"commandToValue.Count:{commandToValue.Count}");
            if (commandToValue.Count == 0)
            {
                Console.Out.WriteLine(HELP_MESSAGE);
                ExitWithCode(EXIT_CODES.ParseArgumentAndBuildCommand);
            }

            return commandToValue;
        }

        /// <summary>
        /// Initalizes Application Environment and Configuration
        /// Setups Services and DbContext
        /// </summary>
        /// <param name="args"></param>
        private void InitializeAndConfigure()
        {
            appDir = PlatformServices.Default.Application.ApplicationBasePath;

            var builder = new ConfigurationBuilder()
                .AddCommandLine(programArgs)
                // No prefix here: a prefix strips itself out of the resulting config key
                // (e.g. Data__AppDbContextConnection would become "AppDbContextConnection",
                // not "Data:AppDbContextConnection"), so the env var never matched the
                // configuration["Data:AppDbContextConnection"] lookup below. That only
                // worked in Development because AddUserSecrets independently supplies
                // "Data:AppDbContextConnection" there; deployed environments like Test have
                // no user secrets, so the connection string was never found.
                .AddEnvironmentVariables()
                .AddUserSecrets(Assembly.GetExecutingAssembly(), true);


            string? environment = Environment.GetEnvironmentVariable("DOTNET_ENVIRONMENT");

            if (string.IsNullOrEmpty(environment))
            {
                environment = "development";
            }

            environment = environment.ToLower();

            if (environment == "development")
            {
                appDir = Directory.GetCurrentDirectory();
            }

            builder.SetBasePath(appDir + "/Config/");
            builder.AddJsonFile("appsettings.json", optional: true)
                .AddJsonFile($"appsettings.{environment.ToLower()}.json", optional: true);

            IConfigurationRoot configuration = builder.Build();

            ValidateRequiredDataConnections(configuration);

            var services = new Microsoft.Extensions.DependencyInjection.ServiceCollection();
            ConfigureServices(configuration, services);
            serviceProvider = services.BuildServiceProvider();


            GlobalConfiguration.Configuration.UseSqlServerStorage(configuration["Data:AppDbContextConnection"], new SqlServerStorageOptions { CommandTimeout = TimeSpan.FromHours(8) });

            //GlobalConfiguration.Configuration.UseSqlServerStorage("Server=(localdb)\\MSSQLLocalDB;Database=Generate;Trusted_Connection=true;MultipleActiveResultSets=true;trustServerCertificate=true;", new SqlServerStorageOptions { CommandTimeout = TimeSpan.FromHours(8) });
            //GlobalConfiguration.Configuration.UseSqlServerStorage("Server=10.0.2.10;Database=generate-test;User ID=generate;Password=78h&LUogZ#qvZ9i;MultipleActiveResultSets=true;trustServerCertificate=true;Connect Timeout=300;", new SqlServerStorageOptions { CommandTimeout = TimeSpan.FromHours(8) });

            // Resolve job types (IAppRepository, IFactReportRepository, ...) from this tool's DI container.
            GlobalConfiguration.Configuration.UseActivator(
                new ServiceProviderJobActivator(serviceProvider.GetRequiredService<IServiceScopeFactory>()));

            // Match generate.background (Program.cs): no automatic retries, so a failed migration job
            // fails once instead of silently re-running up to 10 times with back-off. Hangfire's
            // built-in AutomaticRetryAttribute (10 attempts) is removed first so only this one applies.
            foreach (var retryFilter in GlobalJobFilters.Filters.Where(f => f.Instance is AutomaticRetryAttribute).ToList())
            {
                GlobalJobFilters.Filters.Remove(retryFilter.Instance);
            }
            GlobalJobFilters.Filters.Add(new AutomaticRetryAttribute { Attempts = 0, OnAttemptsExceeded = AttemptsExceededAction.Delete });

            // The Hangfire server itself is only started when a migration is requested (see StartHangfireServer).


        }

        /// <summary>
        /// Fails fast with a clear error when a required Data:* connection string is missing,
        /// instead of letting UseSqlServer/UseSqlServerStorage fail later with a null/empty
        /// connection string (or silently point at no database at all).
        /// </summary>
        private static void ValidateRequiredDataConnections(IConfigurationRoot configuration)
        {
            var missingConnectionNames = RequiredDataConnectionNames
                .Where(connectionName => string.IsNullOrWhiteSpace(configuration[$"Data:{connectionName}"]))
                .ToList();

            if (missingConnectionNames.Count == 0)
            {
                return;
            }

            var missingKeys = string.Join(", ", missingConnectionNames.Select(connectionName => $"Data:{connectionName}"));
            var envKeys = string.Join(", ", missingConnectionNames.Select(connectionName => $"Data__{connectionName}"));

            throw new InvalidOperationException(
                $"Missing required database connection settings: {missingKeys}. Provide these in Config/appsettings*.json under Data or as environment variables: {envKeys}.");
        }
        public void Start()
        {
            try
            {
                InitializeAndConfigure();

                RunTasksBasedOnCommands();
            }
            catch (Exception ex)
            {
                Console.WriteLine("There was an error Running this job");
                // Console.Error.WriteLine(ex.ToString());
                ExitWithCode(EXIT_CODES.Start, ex);
            }
            finally
            {
                // Stop the in-process Hangfire server gracefully (lets an in-flight job finish
                // its current step and removes this server from the Hangfire servers list).
                hangfireServer?.Dispose();
            }
        }

        /// <summary>
        /// Based on arguments passed invokes Different functions
        /// eg. for migrate --migrate ///
        /// for testallfacts --testallfact///
        /// --testfilespec ///
        /// --testfacttype ///
        /// --enabletest  005,001//
        /// --disabletest 005,004//
        /// --schoolyear 2025
        /// </summary>
        /// <param name="args"></param>
        private void RunTasksBasedOnCommands()
        {
            Dictionary<CommandType, string> commandTypeToValueDict = ParseArgumentAndBuildCommand();

            // if --migrate was passed will allow to run migrate and also allow other command to execute
            // so in one inovaction --migrate --testallfact will migrate and run all test
            // --migrate --enabletest will migrate and enabletests
            if (commandTypeToValueDict.ContainsKey(CommandType.MIGRATE))
            {
                RunPreDmc();
                RunMigration(commandTypeToValueDict.GetValueOrDefault(CommandType.MIGRATE, EMPTY_STRING));
            }

            // --enabletest  was passed will enable or disable and allow other commands
            if (commandTypeToValueDict.TryGetValue(CommandType.ENABLE_TEST, out string? enableTestVals))
            {
                EnableOrDisableTests(enableTestVals, true);
                //EnableOrDisableTests(commandToValueDict.GetValueOrDefault(CommandType.ENABLE_TEST, EMPTY_STRING), true);
            }

            // -- --disabltest was passed will enable or disable and allow other commands

            if (commandTypeToValueDict.TryGetValue(CommandType.DISABLE_TEST, out string? disableTestVals))
            {
                EnableOrDisableTests(disableTestVals, false);
                //EnableOrDisableTests(commandToValueDict.GetValueOrDefault(CommandType.DISABLE_TEST, EMPTY_STRING), false);
            }

            // --testallfact was passed, will not run any other command
            if (commandTypeToValueDict.ContainsKey(CommandType.TEST_ALL_FACT))
            {

                ExitWithCodeIfAnyFailed(RunAllTests());
                return;
            }

            // --testbyfactspec was passed, will not run any other command
            if (commandTypeToValueDict.TryGetValue(CommandType.TEST_FACT_BY_SPEC, out string? testFactBySpecVal))
            {
                // The option value is a comma separated list (e.g. "005,006"); split it so each
                // spec is looked up on its own instead of as a single "005,006" key.
                List<string> fileSpecs = testFactBySpecVal
                    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .ToList();
                ExitWithCodeIfAnyFailed(RunTestByFileSpecReportCode(fileSpecs));
                return;
            }

            // --testbyfactype was passed will not run any other command
            if (commandTypeToValueDict.TryGetValue(CommandType.TEST_FACT_BY_TYPE, out string? testFactByTypeVal))
            {
                string[] factTypes = testFactByTypeVal.Split(",");
                ExitWithCodeIfAnyFailed(RunTestByFactType(factTypes));
                //RunTestByFactType(commandToValueDict.GetValueOrDefault(CommandType.TEST_FACT_BY_TYPE, EMPTY_STRING));
                return;
            }
        }

        /// <summary>
        /// After every requested report spec has been attempted (regardless of individual
        /// failures), exits with a non-zero code if any of them failed. Called once at the
        /// end of a run so a single bad spec doesn't prevent the rest from being attempted.
        /// </summary>
        private static void ExitWithCodeIfAnyFailed(List<string> failedReportCodes)
        {
            if (failedReportCodes.Count > 0)
            {
                Console.Error.WriteLine($"Run completed with {failedReportCodes.Count} failed spec(s): {string.Join(",", failedReportCodes)}");
                ExitWithCode(EXIT_CODES.RunTestByFileSpec);
            }
        }

        /// <summary>
        /// updates the GenerateReports.isLocked for given or all report codes
        /// If reportCodeArr is present toogle isLocked only for them
        /// If reportCodeArr ALL that means toggle isLocked for all 
        /// update all or certain reportCode for table GenerateReports.isLocked to 1 or 0 
        /// </summary>
        /// <param name="value">1 means lock, 0 means unlock</param>
        /// <param name="reportCodeArr"> A comma seperated name of reports such as 002,003</param>
        private void toggleReportLock(int value, string[]? reportCodeArr, bool isFactType)
        {
            Console.Out.WriteLine($"Inside toggleReportLock with value:{value},and reportCodeArr:{reportCodeArr}");
            try
            {
                if (reportCodeArr == null || reportCodeArr.Length == 0)
                {
                    Console.WriteLine("Not running toggleReportLock as reportCodeArr is empty");
                    return;

                }
                IAppRepository appRepository = serviceProvider!.GetRequiredService<IAppRepository>();
                Action<string> process = (reportCode) =>
                {
                    string report = reportCode.Equals(ALL_FACT) ? "" : reportCode;
                    if (isFactType) { appRepository.toggleReportLock(report, "", Convert.ToBoolean(value)); }
                    else { appRepository.toggleReportLock("", report, Convert.ToBoolean(value)); }
                   
                };

                using var scope = serviceProvider!.CreateScope();
                var dbContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                if (!reportCodeArr.Contains(ALL_FACT) && reportCodeArr.Length > 0)
                {
                    foreach (var reportCode in reportCodeArr)
                    {
                        process(reportCode);
                    }
                    return;
                }
                else
                {
                    process(ALL_FACT);
                }

            }
            catch (Exception ex)
            {
                Console.Error.Write("Error running toggleReportLock");
                // Console.Error.Write(ex);
                ExitWithCode(EXIT_CODES.ToggleReportLock,ex);
            }
        }
        /// <summary>
        /// Reports whose LEA/School counts are built from another report's output, keyed by the
        /// dependent report. FS052 and FS040 only count students in grades the LEA/School offers,
        /// which RDS.Get_CountSQL reads from the FS039 (Grades Offered) report data; without 039 in
        /// the same run their LEA/School rows are all zero counts.
        /// </summary>
        private static readonly Dictionary<string, string[]> ReportDependencies = new()
        {
            { "052", ["039"] },
            { "040", ["039"] },
        };

        /// <summary>
        /// Adds any reports the requested report codes depend on (e.g. 039 for 052) so they are
        /// locked and generated in the same migration.
        /// </summary>
        private static string[] AddReportDependencies(string[] reportCodes)
        {
            var trimmed = reportCodes.Select(code => code.Trim()).Where(code => code.Length > 0).ToList();
            var dependencies = trimmed
                .SelectMany(code => ReportDependencies.TryGetValue(code, out var deps) ? deps : [])
                .Where(dep => !trimmed.Contains(dep))
                .Distinct()
                .ToList();

            if (dependencies.Count > 0)
            {
                Console.WriteLine($"Adding report dependencies to the migration: {string.Join(",", dependencies)}");
            }

            return [.. trimmed, .. dependencies];
        }

        private void RunMigration(string? migrateFactRecords)
        {
            try
            {

                Console.WriteLine($"Inside RunMigration with migrateFactRecords:{migrateFactRecords}");
                string[]? factsToMigrate = [ALL_FACT];
                bool isFactType = false;
                // all the fact  report codes to array
                if (migrateFactRecords != null && !migrateFactRecords.Contains(ALL_FACT))
                {
                    Dictionary<string, IList<string>> factTypeCodeToReportCodes = factTypeDescriptionToReportCodes(serviceProvider!);
                    factsToMigrate = migrateFactRecords.Split(",");
                    if (factsToMigrate.Length == 1 && factTypeCodeToReportCodes.ContainsKey(factsToMigrate[0])) {
                          isFactType = true;
                    }
                    else
                    {
                        factsToMigrate = AddReportDependencies(factsToMigrate);
                    }
                }


                // unlock all GenerateReports.isLocked to 0
                toggleReportLock(0, [ALL_FACT], isFactType);
                // Only report that came in to be locked or if all report everthing to be locked, GenerateReports.isLocked = 1
                toggleReportLock(1, factsToMigrate, isFactType);
                Console.Out.WriteLine("Inside RunMigration");
                // Refuse to run if another Hangfire server (e.g. generate.background) is processing jobs
                // against this database; otherwise it could pick up some of this run's jobs.
                EnsureNoOtherHangfireServersAreActive();
                StartHangfireServer();

                // Clear the status left by the previous run before enqueueing, so the poll below
                // can only see 'success'/'error' written by this run's jobs (a stale 'success'
                // would otherwise pass after the first poll, a stale 'error' fail immediately).
                ResetMigrationStatusToPending("report");

                IMigrationService migrationService = serviceProvider!.GetRequiredService<IMigrationService>();
                //Console.Out.WriteLine("migrationService is present:" + migrationService);
                migrationService.MigrateData("report");
                //BackgroundJob.Enqueue<IMigrationService>(s =>
                //    s.MigrateData("report")
                //);

                // Poll until the migration completes (success or error), bounded by a max wait time
                // matching the Hangfire command timeout configured in InitializeAndConfigure.
                Console.WriteLine("Waiting for migration to complete...");
                var pollInterval = TimeSpan.FromSeconds(30);
                var maxWait = TimeSpan.FromHours(8);
                var pollDeadline = DateTime.UtcNow + maxWait;
                while (true)
                {
                    System.Threading.Thread.Sleep(pollInterval);
                    using var pollScope = serviceProvider!.CreateScope();
                    var pollContext = pollScope.ServiceProvider.GetRequiredService<AppDbContext>();
                    var dataMigration = pollContext.Set<generate.core.Models.App.DataMigration>()
                        .Where(m => m.DataMigrationType.DataMigrationTypeCode == "report")
                        .Select(m => new { m.DataMigrationStatus.DataMigrationStatusCode })
                        .FirstOrDefault();

                    string statusCode = dataMigration?.DataMigrationStatusCode ?? string.Empty;
                    Console.WriteLine($"Migration status: {statusCode}");

                    if (statusCode == "success")
                    {
                        Console.WriteLine($"Migration finished with status: {statusCode}");
                        break;
                    }

                    if (statusCode == "error")
                    {
                        throw new InvalidOperationException($"Migration finished with status 'error'. Check App.DataMigrationHistories for details.");
                    }

                    if (DateTime.UtcNow >= pollDeadline)
                    {
                        throw new TimeoutException($"Migration did not reach a terminal status within {maxWait}. Last observed status: '{statusCode}'.");
                    }
                }
            }
            catch (Exception ex)
            {
                Console.Error.WriteLine("Error in RunMigration");
                ExitWithCode(EXIT_CODES.RunMigration,ex);
            }
            finally
            {
                Console.WriteLine("Migration Job is Complete");

            }

        }

        /// <summary>
        /// A server whose last heartbeat is within this window is treated as running. Hangfire
        /// servers heartbeat every 30 seconds, so this tolerates a few missed beats while still
        /// ignoring stale entries left behind by a process that was killed.
        /// </summary>
        private static readonly TimeSpan ActiveServerHeartbeatWindow = TimeSpan.FromMinutes(2);

        /// <summary>
        /// Throws if any Hangfire server has sent a heartbeat to this job storage recently.
        /// Must be called before this tool starts its own server, so every match is another process
        /// (typically generate.background) that would compete for the migration jobs.
        /// </summary>
        private static void EnsureNoOtherHangfireServersAreActive()
        {
            var activeSince = DateTime.UtcNow - ActiveServerHeartbeatWindow;
            var activeServers = JobStorage.Current.GetMonitoringApi().Servers()
                .Where(s => s.Heartbeat.HasValue && s.Heartbeat.Value >= activeSince)
                .Select(s => s.Name)
                .ToList();

            if (activeServers.Count > 0)
            {
                throw new InvalidOperationException(
                    $"Another Hangfire server is active against this database ({string.Join(", ", activeServers)}). " +
                    "Stop generate.background (or point the overnight test at a database no background uses) and rerun, " +
                    "so the migration jobs are processed only by this run.");
            }
        }

        /// <summary>
        /// Starts the in-process Hangfire server that executes this run's migration jobs.
        /// It is kept in a field (not a `using` local) so it outlives this method, and is disposed at the end of Start().
        /// </summary>
        private void StartHangfireServer()
        {
            hangfireServer = new BackgroundJobServer(
                new BackgroundJobServerOptions
                {
                    WorkerCount = 1
                });

            Console.WriteLine("Hangfire Server started; it will process migration jobs for the rest of this run.");
        }

        /// <summary>
        /// Sets App.DataMigrations for the given migration type back to 'pending'.
        /// Done directly (not via IAppRepository.StartMigration) so it does not write an extra
        /// "Migration Started" row to App.DataMigrationHistories; the job itself logs that.
        /// </summary>
        private void ResetMigrationStatusToPending(string dataMigrationTypeCode)
        {
            using var scope = serviceProvider!.CreateScope();
            var appContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();

            var pendingStatus = appContext.Set<generate.core.Models.App.DataMigrationStatus>()
                .Single(s => s.DataMigrationStatusCode == "pending");
            var dataMigration = appContext.Set<generate.core.Models.App.DataMigration>()
                .Single(m => m.DataMigrationType.DataMigrationTypeCode == dataMigrationTypeCode);

            dataMigration.DataMigrationStatusId = pendingStatus.DataMigrationStatusId;
            appContext.SaveChanges();

            Console.WriteLine($"Reset '{dataMigrationTypeCode}' migration status to 'pending'.");
        }

        /// <summary>
        /// Run certain database work before running migration
        /// 1.  update ToggleResponses table.ResponseValue 
        /// 2.  update [RDS].[DimSchoolYearDataMigrationTypes] isSelected to 0
        /// 3.  UPDATE [RDS].[DimSchoolYearDataMigrationTypes]  SET IsSelected = 1 for DimSchoolYearId for selected school year
        /// 4.  updates ToggleResponses table field ResponseValue with schoolYear
        /// 5.  Runs a fresh insert to ToggleAssessments
        /// </summary>
        private void RunPreDmc()
        {
            Console.WriteLine("Inside RunPreDmc");
            try
            {
                if (!runPreDmc)
                {
                    Console.WriteLine("PreDmc already ran");
                    return;
                }

                using var scope = serviceProvider!.CreateScope();
                IAppRepository appRepository = scope.ServiceProvider.GetRequiredService<IAppRepository>();
                appRepository.RunBeforeTests(schoolyear);

            }
            catch (Exception ex)
            {
                Console.Error.Write($"Error Running PreDmc");
                // Console.Error.WriteLine(ex);
                ExitWithCode(EXIT_CODES.RunPreDmc, ex);
            }
            finally
            {
                runPreDmc = false;
            }
        }

        private List<string> RunAllTests()
        {
            Console.WriteLine("Inside RullAllTests");

            Dictionary<string, string> allTestStoredProcs = buildFileSpecReportCodeToStoredProc(schoolyear);
            string factSpecValuesSeperatedByComma = string.Join(",", allTestStoredProcs.Keys);
            Console.WriteLine($"All factSpecValuesSeperatedByComma for test all :{factSpecValuesSeperatedByComma}");

            return RunTestByFileSpecReportCode(allTestStoredProcs.Keys.ToList());

        }

        /// <summary>
        /// for fact types given ASSESSEMENT,DROPOUT
        /// runs test for given reportCodes under each fact type
        /// If given ASSESSMENT : runs test for all 050,113,125,126,137,138,139,175,178,179,185,188,189,224,225
        /// </summary>
        /// <param name="factTypeValuesList"></param>
        private List<string> RunTestByFactType(IList<string> factTypeValuesList)
        {
            // Dictionary<string, string> dict = Utils.BuildFactTypeToFileSpec();
            Dictionary<string, IList<string>> factTypeCodeToReportCodes = factTypeDescriptionToReportCodes(serviceProvider!);
            Console.WriteLine("Inside RunTestByFactType factTypeValuesSeperatedByComma:" + TryToString(factTypeValuesList));
            //string[] factTypeArr = factTypeValuesList.

            var failedReportCodes = new List<string>();
            foreach (var item in factTypeValuesList)
            {
                Console.WriteLine("factType came:" + item);
                if (factTypeCodeToReportCodes.TryGetValue(item, out IList<string>? reportCodes))
                {
                    //string reportCodeCommaSeperated = string.Join(",", reportCodes);
                    failedReportCodes.AddRange(RunTestByFileSpecReportCode(reportCodes));
                }
                else
                {
                    Console.WriteLine($"No fileSpec found for factType: {item}");
                }

            }

            return failedReportCodes;
        }

        /// <summary>
        ///
        /// Takes a list of reportCodes 002,005 etc and runs test for them
        /// </summary>
        /// <param name="reportCodeList"></param>
        /// <returns>The report codes whose test failed, so callers can keep going and
        /// report a combined failure at the end instead of aborting immediately.</returns>
        private List<string> RunTestByFileSpecReportCode(IList<string> reportCodeList)
        {
            // string factSpecValuesSeperatedByComma
            string reportCodeListStr = string.Join(",", reportCodeList);
            Console.WriteLine($"Inside RunTestByFileSpec factSpecValuesSeperatedByComma:{reportCodeListStr},runPreDmc:{runPreDmc}");
            //string[] reportCodeList = factSpecValuesSeperatedByComma.Split(",");
            Dictionary<string, string> fileSpecToTestStoredProcWithSchoolYear = Utils.buildFileSpecReportCodeToStoredProc(schoolyear);
            var failedReportCodes = new List<string>();
            try
            {

                foreach (var item in reportCodeList)
                {
                    Console.WriteLine("----------------------------------");
                    Console.WriteLine(">>>Running Test for spec::" + item);
                    var storedProc = fileSpecToTestStoredProcWithSchoolYear.GetValueOrDefault(item, Utils.EMPTY_STRING);
                    if (string.IsNullOrEmpty(storedProc)) {
                        Console.WriteLine($"Test for spec:{item} is not active");
                        continue;
                    }
                    using var scope = serviceProvider!.CreateScope();
                    try
                    {
                        var dbContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                        dbContext.Database.SetCommandTimeout(TimeSpan.FromMinutes(30));
                        Console.WriteLine($"Running storedProc with this command:: {storedProc}");
                        int result = dbContext.Database.ExecuteSqlRaw(
                            storedProc
                        );

                        Console.WriteLine($"Return Code for stored proc {storedProc} is :::{result}");
                    }
                    catch (Exception ex)
                    {
                        // Log and move on to the next report spec instead of aborting the whole
                        // overnight run over a single failure; the run fails at the end instead.
                        Console.Error.WriteLine("Error in RunTestByFileSpec for file spec:" + item);
                        Console.Error.WriteLine(ex);
                        failedReportCodes.Add(item);
                    }
                    Console.WriteLine(">>>Done Running Test for spec::" + item);
                }
            }
            catch (Exception ex)
            {
                // Unexpected failure outside a single spec's try/catch (e.g. building the
                // stored-proc map or creating a DI scope) - this is systemic, not a single
                // spec issue, so it's still fatal.
                Console.Error.WriteLine($"Error in RunTestByFileSpec for file spec:{reportCodeListStr}");
                ExitWithCode(EXIT_CODES.RunTestByFileSpec, ex);

            }

            return failedReportCodes;
        }

        private void EnableOrDisableTests(string fileSpecNumbers, bool enable = true)
        {
            Console.WriteLine($"Inside EnableOrDisableTests enable:{enable} fileSpecNumbers:{fileSpecNumbers}, ");
            IAppRepository appRepository = serviceProvider!.GetRequiredService<IAppRepository>();
            appRepository.EnableOrDisableTests(fileSpecNumbers, enable);
            
        }


    }
}