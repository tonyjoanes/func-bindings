using Azure.Identity;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Hosting;

var host = new HostBuilder()
    .ConfigureFunctionsWorkerDefaults()
    .ConfigureAppConfiguration((context, config) =>
    {
        var built = config.Build();
        var endpoint = built["AppConfig:Endpoint"];

        if (!string.IsNullOrEmpty(endpoint))
        {
            // Loads all FuncBindings:* keys from Azure App Configuration into IConfiguration,
            // trimming the prefix so they are accessible as e.g. "ServiceBus:QueueName".
            //
            // IMPORTANT — scope of this:
            //   This only affects your *worker process* IConfiguration. It makes App Config
            //   values available to injected IConfiguration in your function code.
            //
            //   It does NOT affect how the Functions *host process* (func.exe) resolves trigger
            //   binding expressions like %ServiceBus:QueueName% or the Connection property.
            //   The host resolves those from environment variables / app settings only, before
            //   this code ever runs.
            //
            //   The solution for trigger settings is the @Microsoft.AppConfiguration(...) reference
            //   syntax deployed via Bicep — see infra/function-app.bicep.
            config.AddAzureAppConfiguration(options =>
                options
                    .Connect(new Uri(endpoint), new DefaultAzureCredential())
                    .Select("FuncBindings:*")
                    .TrimKeyPrefix("FuncBindings:"));
        }
    })
    .Build();

await host.RunAsync();
