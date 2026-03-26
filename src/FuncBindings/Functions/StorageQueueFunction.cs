using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;

namespace FuncBindings.Functions;

public class StorageQueueFunction
{
    private readonly ILogger<StorageQueueFunction> _logger;

    public StorageQueueFunction(ILogger<StorageQueueFunction> logger)
    {
        _logger = logger;
    }

    // %Storage:QueueName%
    //   Resolved from the "Storage:QueueName" app setting. In Azure, Bicep deploys this as:
    //     @Microsoft.AppConfiguration(Endpoint=<endpoint>;Key=FuncBindings:Storage:QueueName)
    //   The platform resolves the reference so the host sees the plain queue name.
    //
    // Connection omitted → defaults to AzureWebJobsStorage
    //   AzureWebJobsStorage is set directly (not via App Config reference) because the
    //   Functions host needs it for internal operations before any config provider loads.
    //   In Azure it is set as AzureWebJobsStorage__accountName (managed identity — no secret).
    [Function("StorageQueueProcessor")]
    public void Run(
        [QueueTrigger("%Storage:QueueName%")]
        string message,
        FunctionContext context)
    {
        _logger.LogInformation("Storage queue message received: {Message}", message);
    }
}
