using Azure.Messaging.ServiceBus;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace FuncBindings.Functions;

public class ServiceBusFunction
{
    private readonly ILogger<ServiceBusFunction> _logger;
    private readonly IConfiguration _config;

    public ServiceBusFunction(ILogger<ServiceBusFunction> logger, IConfiguration config)
    {
        _logger = logger;
        _config = config;
    }

    // How the trigger binding settings get their values
    // ──────────────────────────────────────────────────────────────────────────
    // %ServiceBus:QueueName%
    //   The %...% syntax is resolved by the Functions host from app settings.
    //   In Azure, the "ServiceBus:QueueName" app setting is deployed by Bicep as:
    //     @Microsoft.AppConfiguration(Endpoint=<endpoint>;Key=FuncBindings:ServiceBus:QueueName)
    //   The Azure platform resolves this reference *before* the host reads it, so
    //   the host sees the plain queue name string stored in App Config.
    //   Locally, local.settings.json has the direct value.
    //
    // Connection = "ServiceBusConnection"
    //   Tells the host to look for "ServiceBusConnection__fullyQualifiedNamespace" (managed
    //   identity) or "ServiceBusConnection" (connection string) in app settings.
    //   In Azure, "ServiceBusConnection__fullyQualifiedNamespace" is also deployed via Bicep
    //   as an App Configuration reference — same pattern as above.
    //   This means no Service Bus secret ever lives in an environment variable or app setting
    //   directly; the FQDN (not a secret) lives in App Config and the auth is managed identity.
    [Function("ServiceBusProcessor")]
    public void Run(
        [ServiceBusTrigger("%ServiceBus:QueueName%", Connection = "ServiceBusConnection")]
        ServiceBusReceivedMessage message,
        FunctionContext context)
    {
        // IConfiguration here includes values loaded from Azure App Configuration
        // by Program.cs — useful for runtime config like feature flags or thresholds.
        var processingMode = _config["ProcessingMode"] ?? "default";

        _logger.LogInformation(
            "Service Bus message received. MessageId={MessageId}, ProcessingMode={ProcessingMode}, Body={Body}",
            message.MessageId,
            processingMode,
            message.Body.ToString());
    }
}
