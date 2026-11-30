using Hangfire;
using Microsoft.Extensions.DependencyInjection;
using System;

namespace generate.overnighttest
{
    /// <summary>
    /// Lets the in-process Hangfire server build job instances (e.g. IAppRepository,
    /// IFactReportRepository) from this tool's DI container. Each job runs in its own
    /// DI scope, so scoped DbContexts are not shared between jobs. Without this, Hangfire's
    /// default activator can only construct concrete types with parameterless constructors
    /// and every enqueued migration job would fail to start.
    /// </summary>
    internal sealed class ServiceProviderJobActivator : JobActivator
    {
        private readonly IServiceScopeFactory _scopeFactory;

        public ServiceProviderJobActivator(IServiceScopeFactory scopeFactory)
        {
            _scopeFactory = scopeFactory ?? throw new ArgumentNullException(nameof(scopeFactory));
        }

        public override JobActivatorScope BeginScope(JobActivatorContext context)
        {
            return new ServiceScopeJobActivatorScope(_scopeFactory.CreateScope());
        }

        private sealed class ServiceScopeJobActivatorScope : JobActivatorScope
        {
            private readonly IServiceScope _scope;

            public ServiceScopeJobActivatorScope(IServiceScope scope)
            {
                _scope = scope;
            }

            public override object Resolve(Type type)
            {
                return ActivatorUtilities.GetServiceOrCreateInstance(_scope.ServiceProvider, type);
            }

            public override void DisposeScope()
            {
                _scope.Dispose();
            }
        }
    }
}
